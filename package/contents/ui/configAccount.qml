import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "TodoistApi.js" as Api

ColumnLayout {
    id: page

    property bool busy: false
    property bool saved: false
    property string statusMessage: ""
    property double retryAt: 0
    readonly property bool canSave: !busy && tokenField.text.trim().length > 0

    TodoistWallet {
        id: wallet
        appletId: plasmoid.id
    }

    TodoistRequest {
        id: verification
    }

    Component.onCompleted: checkWallet()

    function finish(message) {
        statusMessage = message
        busy = false
    }

    function checkWallet() {
        busy = true
        statusMessage = i18n("Checking KWallet…")
        wallet.exists().then(found => {
            saved = found
            finish("")
        }, error => finish(error.message))
    }

    function notifyWidget() {
        // The configuration dialog runs in a separate QML engine.
        plasmoid.configuration.walletRevision = (plasmoid.configuration.walletRevision + 1) & 0x7fffffff
    }

    function saveToken() {
        if (!canSave) {
            return
        }
        const token = tokenField.text.trim()
        if (/[\s\x00-\x1f\x7f]/.test(token)) {
            finish(i18n("The token contains spaces or invalid characters. Copy it again from Todoist."))
            return
        }
        if (Date.now() < retryAt) {
            finish(i18n("Todoist has rate-limited requests. Wait before trying again."))
            return
        }

        busy = true
        statusMessage = i18n("Verifying the token…")
        verification.send("GET", "/projects?limit=1", token, (status, body, retryAfter) => {
            if (status !== 200) {
                switch (status) {
                case 0:
                    finish(i18n("Could not reach Todoist. Try again."))
                    break
                case 401:
                case 403:
                    finish(i18n("Todoist rejected the token. Check it and try again."))
                    break
                case 429:
                    retryAt = Date.now() + Api.retryDelay(retryAfter, body, Date.now())
                    finish(i18n("Todoist has rate-limited requests. Wait before trying again."))
                    break
                default:
                    finish(i18n("Verification failed (HTTP %1).", status))
                }
                return
            }
            try {
                Api.parsePage(body)
            } catch (error) {
                finish(i18n("Todoist returned an unexpected response."))
                return
            }
            statusMessage = i18n("Saving the token in KWallet…")
            wallet.saveToken(token).then(() => {
                notifyWidget()
                saved = true
                tokenField.clear()
                finish("")
            }, error => finish(error.message))
        })
    }

    function disconnectAccount() {
        busy = true
        statusMessage = i18n("Removing the token from KWallet…")
        wallet.removeToken().then(() => {
            notifyWidget()
            saved = false
            tokenField.clear()
            finish("")
        }, error => finish(error.message))
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop
        Layout.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing

        QQC2.Label {
            Layout.fillWidth: true
            text: page.statusMessage || (page.saved ? i18n("Token saved in KWallet") : i18n("Account disconnected"))
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 28
            spacing: Kirigami.Units.smallSpacing

            QQC2.Label {
                id: tokenLabel

                Layout.fillWidth: true
                font.bold: true
                text: i18n("Personal API token")
                wrapMode: Text.Wrap
            }

            QQC2.Label {
                id: tokenHelp

                Layout.fillWidth: true
                text: i18n("Use the personal API token from your Todoist account. In Todoist on the web, go to Settings → Integrations → Developer, choose Copy API token, and paste it here.")
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
            }

            QQC2.Button {
                text: i18n("Open Todoist integrations")
                flat: true
                onClicked: Qt.openUrlExternally("https://app.todoist.com/app/settings/integrations")
            }

            QQC2.TextField {
                id: tokenField

                Layout.fillWidth: true
                Accessible.name: tokenLabel.text
                Accessible.description: tokenHelp.text
                placeholderText: page.saved ? i18n("Paste a new token") : i18n("Paste the API token")
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                readOnly: page.busy
                onAccepted: page.saveToken()
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            QQC2.Button {
                text: i18n("Verify and save in KWallet")
                enabled: page.canSave
                onClicked: page.saveToken()
            }

            QQC2.Button {
                text: i18n("Check KWallet again")
                visible: page.statusMessage.length > 0 && !page.busy
                onClicked: page.checkWallet()
            }

            QQC2.Button {
                text: i18n("Disconnect account")
                visible: page.saved
                enabled: !page.busy
                onClicked: page.disconnectAccount()
            }
        }
    }
}
