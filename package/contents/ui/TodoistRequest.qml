import QtQuick

QtObject {
    id: transport

    property var request: null
    property var onResponse: null
    property Timer timeout: Timer {
        interval: 15000
        onTriggered: {
            const callback = transport.onResponse
            transport.abort()
            callback(0, "", "")
        }
    }

    function send(method, path, token, callback) {
        abort()
        const xhr = new XMLHttpRequest()
        request = xhr
        onResponse = callback
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || request !== xhr) {
                return
            }
            const status = xhr.status
            const body = xhr.responseText
            const retryAfter = status === 429 ? xhr.getResponseHeader("Retry-After") : ""
            timeout.stop()
            request = null
            onResponse = null
            xhr.onreadystatechange = null
            callback(status, body, retryAfter)
        }
        try {
            xhr.open(method, "https://api.todoist.com/api/v1" + path, true)
            xhr.setRequestHeader("Authorization", "Bearer " + token)
            xhr.setRequestHeader("Accept", "application/json")
            timeout.start()
            xhr.send()
        } catch (error) {
            abort()
            callback(0, "", "")
        }
    }

    function abort() {
        timeout.stop()
        const xhr = request
        request = null
        onResponse = null
        if (xhr !== null) {
            xhr.onreadystatechange = null
            xhr.abort()
        }
    }

    Component.onDestruction: abort()
}
