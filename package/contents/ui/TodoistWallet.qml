import QtQuick
import org.kde.plasma.workspace.dbus as DBus

QtObject {
    required property int appletId

    readonly property string applicationId: "io.github.franjsco.todoist"
    readonly property string entryKey: "personal-api-token-" + appletId

    function call(member, signature, args) {
        return new Promise((resolve, reject) => {
            const reply = DBus.SessionBus.asyncCall({
                service: "org.kde.kwalletd6",
                path: "/modules/kwalletd6",
                iface: "org.kde.KWallet",
                member: member,
                signature: signature,
                arguments: args
            })
            function finish() {
                const failed = reply.isError
                const result = reply.value
                // Plasma can wrap D-Bus scalars in QML value types.
                const value = result?.value ?? result
                reply.destroy()
                if (failed) {
                    reject(new Error(i18n("KWallet did not respond. Check that the service is running.")))
                } else {
                    resolve(value)
                }
            }
            if (reply.isFinished) {
                finish()
            } else {
                reply.finished.connect(finish)
            }
        })
    }

    function localWallet() {
        return call("isEnabled", "", []).then(enabled => {
            if (!enabled) {
                throw new Error(i18n("KWallet is disabled. Enable it to connect Todoist."))
            }
            return call("localWallet", "", [])
        }).then(name => {
            if (!name) {
                throw new Error(i18n("The local KWallet is unavailable."))
            }
            return name
        })
    }

    function hasToken(name) {
        return call("keyDoesNotExist", "(sss)", [name, applicationId, entryKey]).then(missing => !missing)
    }

    function withWallet(name, operation) {
        const appId = applicationId
        return call("open", "(sxs)", [name, 0, appId]).then(handle => {
            if (!Number.isInteger(handle)) {
                throw new Error(i18n("KWallet returned an invalid wallet handle."))
            }
            if (handle < 0) {
                throw new Error(i18n("KWallet could not open the wallet “%1”. Unlock it in KDE Wallet Manager and try again.", name))
            }
            return Promise.resolve().then(() => operation(handle)).then(value => {
                call("close", "(ibs)", [handle, false, appId]).catch(() => {})
                return value
            }, error => {
                call("close", "(ibs)", [handle, false, appId]).catch(() => {})
                throw error
            })
        })
    }

    function exists() {
        return localWallet().then(name => hasToken(name))
    }

    function readToken() {
        return localWallet().then(name => hasToken(name).then(found => {
            if (!found) {
                return ""
            }
            return withWallet(name, handle => call("readPassword", "(isss)", [handle, applicationId, entryKey, applicationId]))
                .then(token => {
                    if (typeof token !== "string" || token.length === 0) {
                        throw new Error(i18n("Could not read the token from KWallet."))
                    }
                    return token
                })
        }))
    }

    function saveToken(token) {
        return localWallet().then(name => withWallet(name, handle => {
            const folderArgs = [handle, applicationId, applicationId]
            return call("hasFolder", "(iss)", folderArgs)
                .then(found => found || call("createFolder", "(iss)", folderArgs))
                .then(created => {
                    if (!created) {
                        throw new Error(i18n("Could not create the folder in KWallet."))
                    }
                    return call("writePassword", "(issss)", [handle, applicationId, entryKey, token, applicationId])
                }).then(result => {
                    if (result !== 0) {
                        throw new Error(i18n("Could not save the token in KWallet."))
                    }
                })
        }))
    }

    function removeToken() {
        return localWallet().then(name => hasToken(name).then(found => {
            if (!found) {
                return
            }
            return withWallet(name, handle => call("removeEntry", "(isss)", [handle, applicationId, entryKey, applicationId]))
                .then(result => {
                    if (result !== 0) {
                        throw new Error(i18n("Could not remove the token from KWallet."))
                    }
                })
        }))
    }
}
