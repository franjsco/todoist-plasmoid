import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("Todoist Account")
        icon: "user-identity"
        source: "configAccount.qml"
    }

    ConfigCategory {
        name: i18n("Behavior")
        icon: "preferences-system"
        source: "configBehavior.qml"
    }
}
