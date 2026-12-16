import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as Templates
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmoidItem {
    TodoistTasks {
        id: tasks
        appletId: Plasmoid.id
        walletRevision: Plasmoid.configuration.walletRevision
        upcomingDays: Math.max(1, Math.min(365, Plasmoid.configuration.upcomingDays))
        initialUpcoming: Plasmoid.configuration.initialView === 1
    }

    Timer {
        interval: 1000 * Math.max(30, Math.min(3600, Plasmoid.configuration.refreshIntervalSeconds))
        repeat: true
        running: tasks.ready
        onTriggered: tasks.refresh()
    }

    switchWidth: Kirigami.Units.gridUnit * 14
    switchHeight: Kirigami.Units.gridUnit * 10
    preferredRepresentation: Plasmoid.formFactor === PlasmaCore.Types.Planar ? fullRepresentation : null

    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 14
        Layout.minimumHeight: Kirigami.Units.gridUnit * 10

        ColumnLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing / 2

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing / 2
                Layout.rightMargin: Kirigami.Units.smallSpacing / 2
                spacing: Kirigami.Units.smallSpacing

                Kirigami.Icon {
                    Layout.leftMargin: Kirigami.Units.smallSpacing
                    Layout.preferredWidth: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing
                    Layout.preferredHeight: Layout.preferredWidth
                    source: Plasmoid.icon
                }

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    topPadding: Kirigami.Units.smallSpacing * 2
                    bottomPadding: topPadding
                    text: "Todoist"
                    font.bold: true
                    elide: Text.ElideRight
                }

                PlasmaComponents.ComboBox {
                    id: viewSelector

                    model: [i18n("Today"), i18n("Upcoming")]
                    currentIndex: tasks.upcoming ? 1 : 0
                    enabled: tasks.ready
                    Accessible.name: i18n("Task view")
                    onActivated: index => { tasks.upcoming = index === 1 }
                }

                PlasmaComponents.ToolButton {
                    icon.name: "view-refresh"
                    Accessible.name: i18n("Refresh tasks")
                    visible: tasks.ready
                    enabled: !tasks.refreshing
                    onClicked: tasks.refresh()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                Layout.rightMargin: Kirigami.Units.smallSpacing
                visible: tasks.ready && tasks.message.length > 0

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: tasks.message
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                }

                PlasmaComponents.Button {
                    text: i18n("Retry")
                    enabled: !tasks.refreshing
                    onClicked: tasks.refresh()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: Kirigami.Units.smallSpacing / 2
                radius: Kirigami.Units.smallSpacing
                color: Qt.tint(Qt.alpha(Kirigami.Theme.backgroundColor, 1), Qt.rgba(1, 1, 1, 0.05))
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.16)

                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - 2 * Kirigami.Units.smallSpacing
                    visible: !tasks.ready

                    PlasmaComponents.Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: tasks.accountMessage || i18n("Connect your account to see your tasks.")
                        textFormat: Text.PlainText
                    }

                    PlasmaComponents.Button {
                        Layout.alignment: Qt.AlignHCenter
                        enabled: !tasks.walletBusy
                        text: i18n("Connect Todoist")
                        onClicked: Plasmoid.internalAction("configure")?.trigger()
                    }

                    PlasmaComponents.Button {
                        Layout.alignment: Qt.AlignHCenter
                        visible: !tasks.walletBusy && tasks.accountMessage.length > 0
                        text: i18n("Retry")
                        onClicked: tasks.reloadToken()
                    }
                }

                PlasmaComponents.BusyIndicator {
                    anchors.centerIn: parent
                    running: tasks.ready && tasks.refreshing && taskList.count === 0
                    visible: running
                }

                PlasmaComponents.Label {
                    anchors.centerIn: parent
                    text: i18n("No tasks")
                    visible: tasks.ready && taskList.count === 0 && !tasks.refreshing && tasks.message.length === 0
                }

                PlasmaComponents.ProgressBar {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    z: 1
                    visible: tasks.ready && tasks.refreshing && taskList.count > 0
                    indeterminate: true
                }

                PlasmaComponents.ScrollView {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing
                    visible: tasks.ready && taskList.count > 0

                    ListView {
                        id: taskList

                        clip: true
                        model: tasks.rows

                        delegate: ColumnLayout {
                            id: taskRow

                            required property int index
                            required property string taskId
                            required property string title
                            required property string dueLabel
                            required property string duePeriod
                            required property bool recurring
                            required property string deadlineLabel
                            required property string deadlinePeriod
                            required property string projectName
                            required property var labels
                            readonly property bool completing: tasks.completingId === taskId
                            readonly property int metadataIconSize: Kirigami.Units.iconSizes.small - 2
                            readonly property real metadataIconOpacity: 0.55
                            readonly property real secondaryTextOpacity: 0.78
                            readonly property bool darkBackground: Kirigami.Theme.backgroundColor.hslLightness < 0.5
                            readonly property color dueColor: dateColor(duePeriod)
                            readonly property color deadlineColor: dateColor(deadlinePeriod)

                            width: ListView.view.width
                            spacing: 0

                            function dateColor(period) {
                                switch (period) {
                                case "today":
                                    return Kirigami.Theme.positiveTextColor
                                case "tomorrow":
                                    return darkBackground ? "#ffb46f" : "#a94b00"
                                case "currentMonth":
                                    return darkBackground ? "#c4a0ff" : "#6f42b5"
                                default:
                                    return darkBackground ? "#b3b3b3" : "#666666"
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: Kirigami.Units.largeSpacing
                                spacing: Kirigami.Units.smallSpacing * 1.5

                                Templates.CheckBox {
                                    id: completionBox

                                    Layout.alignment: Qt.AlignVCenter
                                    implicitWidth: Kirigami.Units.gridUnit + leftPadding + rightPadding
                                    implicitHeight: Kirigami.Units.gridUnit + topPadding + bottomPadding
                                    padding: Kirigami.Units.smallSpacing
                                    enabled: tasks.canComplete
                                    Accessible.name: i18n("Complete %1", taskRow.title)
                                    nextCheckState: () => Qt.Unchecked
                                    onClicked: tasks.complete(taskRow.taskId)

                                    indicator: Rectangle {
                                        implicitWidth: Math.round(Kirigami.Units.gridUnit * 0.85)
                                        implicitHeight: implicitWidth
                                        anchors.centerIn: parent
                                        radius: width / 2
                                        color: "transparent"
                                        border.color: Kirigami.Theme.textColor
                                        border.width: completionBox.activeFocus ? 2 : 1

                                        PlasmaComponents.BusyIndicator {
                                            anchors.fill: parent
                                            running: taskRow.completing
                                            visible: running
                                        }
                                    }
                                }

                                PlasmaComponents.Label {
                                    id: taskTitle

                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    Layout.alignment: Qt.AlignVCenter
                                    text: taskRow.title
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                }

                                PlasmaComponents.Label {
                                    Layout.maximumWidth: taskRow.width / 3
                                    Layout.alignment: Qt.AlignVCenter
                                    visible: taskRow.projectName.length > 0
                                    rightPadding: Kirigami.Units.smallSpacing * 1.5
                                    text: taskRow.projectName
                                    opacity: taskRow.secondaryTextOpacity
                                    textFormat: Text.PlainText
                                    horizontalAlignment: Text.AlignRight
                                    elide: Text.ElideRight
                                }
                            }

                            Flickable {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.leftMargin: taskTitle.x
                                Layout.rightMargin: Kirigami.Units.smallSpacing
                                Layout.bottomMargin: Kirigami.Units.largeSpacing
                                Layout.preferredHeight: metadataRow.implicitHeight
                                    + (contentWidth > width ? metadataScrollBar.implicitHeight : 0)
                                visible: metadataRow.implicitWidth > 0

                                clip: true
                                flickableDirection: Flickable.HorizontalFlick
                                boundsBehavior: Flickable.StopAtBounds
                                contentWidth: metadataRow.implicitWidth
                                contentHeight: height
                                interactive: contentWidth > width

                                PlasmaComponents.ScrollBar.horizontal: PlasmaComponents.ScrollBar {
                                    id: metadataScrollBar

                                    policy: PlasmaComponents.ScrollBar.AsNeeded
                                }

                                RowLayout {
                                    id: metadataRow

                                    width: implicitWidth
                                    height: implicitHeight
                                    spacing: Kirigami.Units.largeSpacing

                                    RowLayout {
                                        spacing: Kirigami.Units.smallSpacing
                                        visible: taskRow.dueLabel.length > 0 || taskRow.recurring

                                        Kirigami.Icon {
                                            Layout.preferredWidth: taskRow.metadataIconSize
                                            Layout.preferredHeight: Layout.preferredWidth
                                            source: "view-calendar-month-symbolic"
                                            isMask: true
                                            color: taskRow.dueColor
                                            opacity: taskRow.metadataIconOpacity
                                            visible: taskRow.dueLabel.length > 0
                                            Accessible.ignored: true
                                        }

                                        Text {
                                            text: taskRow.dueLabel
                                            textFormat: Text.PlainText
                                            font: Kirigami.Theme.smallFont
                                            color: taskRow.dueColor
                                            visible: text.length > 0
                                        }

                                        Kirigami.Icon {
                                            Layout.preferredWidth: taskRow.metadataIconSize
                                            Layout.preferredHeight: Layout.preferredWidth
                                            source: "task-recurring"
                                            isMask: true
                                            color: taskRow.dueColor
                                            opacity: taskRow.metadataIconOpacity
                                            visible: taskRow.recurring
                                            Accessible.role: Accessible.Graphic
                                            Accessible.name: i18n("Recurring task")
                                        }
                                    }

                                    RowLayout {
                                        spacing: Kirigami.Units.smallSpacing
                                        visible: taskRow.deadlineLabel.length > 0

                                        Item {
                                            id: deadlineIcon

                                            Layout.preferredWidth: taskRow.metadataIconSize
                                            Layout.preferredHeight: Layout.preferredWidth
                                            opacity: taskRow.metadataIconOpacity
                                            Accessible.ignored: true

                                            Repeater {
                                                model: [0.85, 0.55, 0.25]

                                                Rectangle {
                                                    required property real modelData

                                                    anchors.centerIn: parent
                                                    width: Math.round(deadlineIcon.width * modelData)
                                                    height: width
                                                    radius: width / 2
                                                    color: "transparent"
                                                    border.color: taskRow.deadlineColor
                                                    border.width: 1
                                                }
                                            }
                                        }

                                        PlasmaComponents.Label {
                                            text: taskRow.deadlineLabel
                                            textFormat: Text.PlainText
                                            font: Kirigami.Theme.smallFont
                                            color: taskRow.deadlineColor
                                            Accessible.name: i18n("Deadline: %1", text)
                                        }
                                    }

                                    Repeater {
                                        model: taskRow.labels

                                        RowLayout {
                                            required property string labelName

                                            spacing: Kirigami.Units.smallSpacing / 2

                                            Kirigami.Icon {
                                                Layout.preferredWidth: taskRow.metadataIconSize
                                                Layout.preferredHeight: Layout.preferredWidth
                                                source: "tag"
                                                opacity: taskRow.metadataIconOpacity
                                                Accessible.ignored: true
                                            }

                                            PlasmaComponents.Label {
                                                text: labelName
                                                opacity: taskRow.secondaryTextOpacity
                                                textFormat: Text.PlainText
                                                font: Kirigami.Theme.smallFont
                                            }
                                        }
                                    }
                                }
                            }

                            Kirigami.Separator {
                                Layout.fillWidth: true
                                Layout.leftMargin: Kirigami.Units.smallSpacing
                                Layout.rightMargin: Kirigami.Units.smallSpacing
                                visible: taskRow.index + 1 < taskList.count
                            }
                        }
                    }
                }
            }
        }
    }
}
