import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    property alias cfg_refreshIntervalSeconds: intervalField.value
    property alias cfg_upcomingDays: upcomingDaysField.value
    property alias cfg_initialView: initialViewField.currentIndex

    Kirigami.Separator {
        Kirigami.FormData.label: i18n("Task list")
        Kirigami.FormData.isSection: true
    }

    QQC2.ComboBox {
        id: initialViewField

        Kirigami.FormData.label: i18n("Startup view")
        Accessible.name: i18n("Startup view")
        model: [i18n("Today"), i18n("Upcoming")]
    }

    QQC2.SpinBox {
        id: upcomingDaysField

        Kirigami.FormData.label: i18n("Days to show in Upcoming")
        Accessible.name: i18n("Days to show in Upcoming, including today")
        from: 1
        to: 365
        value: 30
        editable: true
    }

    Kirigami.Separator {
        Kirigami.FormData.label: i18n("Automatic refresh")
        Kirigami.FormData.isSection: true
    }

    QQC2.SpinBox {
        id: intervalField

        Kirigami.FormData.label: i18n("Refresh interval (seconds)")
        Accessible.name: i18n("Refresh interval in seconds")
        from: 30
        to: 3600
        value: 300
        editable: true
    }
}
