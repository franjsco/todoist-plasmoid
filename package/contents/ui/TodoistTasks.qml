import QtQuick
import "TodoistApi.js" as Api

QtObject {
    id: client

    required property int appletId
    required property int walletRevision
    required property int upcomingDays
    required property bool initialUpcoming
    readonly property ListModel rows: ListModel {}
    readonly property bool ready: token.length > 0
    readonly property bool canComplete: ready && !reconcileRequired && !completingId
    readonly property string message: refreshError || completionError

    property bool upcoming: false
    property bool refreshing: false
    property bool walletBusy: false
    property string accountMessage: ""
    property string completingId: ""
    property string refreshError: ""
    property string completionError: ""
    property bool afterCompletion: false
    property bool reconcileRequired: false
    property double retryAt: 0
    property int accountGeneration: 0
    property bool initialized: false
    property string token: ""

    property TodoistWallet wallet: TodoistWallet { appletId: client.appletId }
    property TodoistRequest readRequest: TodoistRequest {}
    property TodoistRequest closeRequest: TodoistRequest {}
    property Timer retryTimer: Timer { onTriggered: client.refresh() }

    Component.onCompleted: {
        upcoming = initialUpcoming
        initialized = true
        reloadToken()
    }
    onWalletRevisionChanged: {
        if (initialized) {
            reloadToken()
        }
    }
    onUpcomingChanged: refreshView()
    onUpcomingDaysChanged: {
        if (upcoming) {
            refreshView()
        }
    }

    function refreshView() {
        if (initialized) {
            rows.clear()
            restartRefresh()
        }
    }

    function reloadToken() {
        const generation = ++accountGeneration
        clearAccount()
        walletBusy = true
        accountMessage = i18n("Reading the token from KWallet…")
        wallet.readToken().then(value => {
            if (generation === accountGeneration) {
                token = value
                accountMessage = ""
                walletBusy = false
                refresh()
            }
        }, error => {
            if (generation === accountGeneration) {
                accountMessage = error.message
                walletBusy = false
            }
        })
    }

    function clearAccount() {
        token = ""
        readRequest.abort()
        closeRequest.abort()
        retryTimer.stop()
        refreshing = false
        completingId = ""
        refreshError = ""
        completionError = ""
        afterCompletion = false
        reconcileRequired = false
        retryAt = 0
        rows.clear()
    }

    function handleRejectedToken() {
        clearAccount()
        accountMessage = i18n("Todoist rejected the token. Check it in the settings.")
    }

    function retryPending() {
        const remaining = retryAt - Date.now()
        if (remaining <= 0) {
            return false
        }
        retryTimer.interval = Math.min(2147483647, Math.ceil(remaining))
        retryTimer.restart()
        return true
    }

    function refresh() {
        if (!ready || refreshing) {
            return
        }
        if (retryPending()) {
            return
        }
        retryTimer.stop()
        refreshing = true
        const load = {
            projects: new Map(), ids: new Set(), cursors: new Set(), rows: [], now: new Date(),
            filter: Api.taskFilter(upcoming, upcomingDays),
            relativeLabels: { today: i18n("Today"), tomorrow: i18n("Tomorrow") }
        }
        loadPage("projects", null, load)
    }

    function restartRefresh() {
        readRequest.abort()
        refreshing = false
        refresh()
    }

    function loadPage(resource, cursor, load) {
        if (retryAt > Date.now()) {
            failRefresh(i18n("Todoist has rate-limited requests. Refreshing will resume automatically."))
            return
        }
        readRequest.send("GET", Api.pagePath(resource, load.filter, cursor), token, (status, body, retryAfter) => {
            if (status === 401) {
                handleRejectedToken()
                return
            }
            if (status !== 200) {
                failRefresh(responseError(status, body, retryAfter))
                return
            }

            let page
            try {
                page = Api.parsePage(body)
                for (const item of page.results) {
                    if (resource === "projects") {
                        load.projects.set(item.id, item.name)
                    } else if (!load.ids.has(item.id)) {
                        load.rows.push(Api.taskRow(item, load.projects, load.now, load.relativeLabels))
                        load.ids.add(item.id)
                    }
                }
            } catch (error) {
                failRefresh(i18n("Todoist returned an unexpected page."))
                return
            }

            if (page.next_cursor !== null) {
                if (load.cursors.has(page.next_cursor)) {
                    failRefresh(i18n("Todoist returned the same cursor twice."))
                    return
                }
                load.cursors.add(page.next_cursor)
                loadPage(resource, page.next_cursor, load)
            } else if (resource === "projects") {
                load.cursors.clear()
                loadPage("tasks", null, load)
            } else {
                load.rows.sort((first, second) => first.sortDay - second.sortDay || first.sortTime - second.sortTime)
                rows.clear()
                for (const row of load.rows) {
                    rows.append(row)
                }
                refreshing = false
                afterCompletion = false
                reconcileRequired = false
                refreshError = ""
            }
        })
    }

    function failRefresh(error) {
        refreshError = afterCompletion ? i18n("Task completed. Could not refresh the task list. %1", error) : error
        refreshing = false
        retryPending()
    }

    function responseError(status, body, retryAfter) {
        switch (status) {
        case 0:
            return i18n("Could not reach Todoist. Try again.")
        case 403:
            return i18n("The account does not have access to this Todoist resource.")
        case 429:
            retryAt = Math.max(retryAt, Date.now() + Api.retryDelay(retryAfter, body, Date.now()))
            return i18n("Todoist has rate-limited requests. Refreshing will resume automatically.")
        default:
            return i18n("Todoist request failed (HTTP %1).", status)
        }
    }

    function rowForTask(taskId) {
        for (let index = 0; index < rows.count; ++index) {
            if (rows.get(index).taskId === taskId) {
                return index
            }
        }
        return -1
    }

    function complete(taskId) {
        if (!canComplete || rowForTask(taskId) === -1) {
            return
        }
        if (retryPending()) {
            completionError = i18n("Wait before completing the task. Todoist has rate-limited requests.")
            return
        }
        completingId = taskId
        completionError = ""
        const path = "/tasks/" + encodeURIComponent(taskId) + "/close"
        closeRequest.send("POST", path, token, (status, body, retryAfter) => {
            completingId = ""
            if (status === 204) {
                const index = rowForTask(taskId)
                if (index >= 0) {
                    rows.remove(index)
                }
                afterCompletion = true
                refreshError = ""
                restartRefresh()
            } else if (status === 401) {
                handleRejectedToken()
            } else if (status === 0 || status >= 500) {
                completionError = i18n("Could not confirm task completion. Check the refreshed task list.")
                reconcileRequired = true
                restartRefresh()
            } else {
                completionError = responseError(status, body, retryAfter)
                retryPending()
            }
        })
    }
}
