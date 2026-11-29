// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Window
import app.nectarlink

// Small floating left-edge indicator for Air Mouse / Pointer Flow platform switching.
// Collapsed to a slim edge pill; expands on hover or click to pick the target platform.
Window {
    id: edgeWin

    title: qsTr("LinkHub Air Mouse")
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    visible: DeviceList.count > 0

    property bool expanded: false
    readonly property var workArea: AppController.workArea()
    readonly property real dpr: Screen.devicePixelRatio > 0 ? Screen.devicePixelRatio : 1
    readonly property real areaX: workArea && workArea.width ? workArea.x / dpr : Screen.virtualX
    readonly property real areaY: workArea && workArea.height ? workArea.y / dpr : Screen.virtualY
    readonly property real areaH: workArea && workArea.height ? workArea.height / dpr : (Screen.desktopAvailableHeight > 0 ? Screen.desktopAvailableHeight : 1080)

    readonly property bool activeLeft: Preferences.phoneBeside.length > 0 && Preferences.phoneBesideSide === "left"
    readonly property string activeDeviceName: {
        if (!activeLeft) return ""
        const row = DeviceList.rowOf(Preferences.phoneBeside)
        return row >= 0 ? DeviceList.deviceNameAt(row) : ""
    }

    width: expanded ? 248 : 14
    height: expanded ? Math.min(360, Math.max(180, 96 + DeviceList.count * 44)) : 88
    x: areaX
    y: areaY + Math.round((areaH - height) / 2)

    Timer {
        id: collapseTimer
        interval: 260
        onTriggered: edgeWin.expanded = false
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: {
            collapseTimer.stop()
            edgeWin.expanded = true
        }
        onExited: collapseTimer.restart()
        onClicked: edgeWin.expanded = !edgeWin.expanded
    }

    // Collapsed slim left-edge indicator pill
    Rectangle {
        visible: !edgeWin.expanded
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 8
        height: 76
        radius: 4
        color: edgeWin.activeLeft
            ? Theme.primary
            : Qt.rgba(Theme.surfaceContent.r, Theme.surfaceContent.g, Theme.surfaceContent.b, Theme.dark ? 0.35 : 0.25)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, Theme.dark ? 0.22 : 0.45)

        Rectangle {
            anchors.centerIn: parent
            width: 4
            height: 22
            radius: 2
            color: edgeWin.activeLeft ? Theme.primaryContent : Theme.surface
            opacity: 0.9
        }
    }

    // Expanded compact platform-switcher card
    Rectangle {
        visible: edgeWin.expanded
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.topMargin: 4
        anchors.bottomMargin: 4
        anchors.rightMargin: 4
        radius: Theme.radiusLg
        color: Theme.dark ? Qt.rgba(0.08, 0.12, 0.18, 0.94) : Qt.rgba(0.97, 0.98, 1.0, 0.95)
        border.width: 1
        border.color: edgeWin.activeLeft ? Theme.primary : Theme.outlineVariant

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            Row {
                width: parent.width
                spacing: 8
                Rectangle {
                    width: 8; height: 8; radius: 4
                    anchors.verticalCenter: parent.verticalCenter
                    color: edgeWin.activeLeft ? Theme.primary : Theme.outline
                }
                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "label"
                    text: edgeWin.activeLeft && edgeWin.activeDeviceName.length > 0
                        ? qsTr("Air Mouse → %1").arg(edgeWin.activeDeviceName)
                        : qsTr("Pindah Platform (Kiri)")
                    elide: Text.ElideRight
                    width: parent.width - 16
                }
            }

            Divider { width: parent.width }

            Repeater {
                model: DeviceList
                delegate: Rectangle {
                    id: devItem
                    required property int index
                    required property string deviceId
                    required property string name
                    required property string kind
                    required property bool online
                    readonly property bool selectedTarget: edgeWin.activeLeft && Preferences.phoneBeside === devItem.deviceId

                    width: parent.width
                    height: 38
                    radius: Theme.radiusMd
                    color: selectedTarget
                        ? Theme.primaryContainer
                        : (devMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent")

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        StatusDot {
                            anchors.verticalCenter: parent.verticalCenter
                            online: devItem.online
                        }
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16; height: 16
                            path: devItem.kind === "tablet" || devItem.kind === "phone" ? Icons.phone : Icons.laptop
                            color: devItem.selectedTarget ? Theme.primaryContainerContent : Theme.surfaceContent
                        }
                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 48
                            role: "bodySmall"
                            text: devItem.name
                            color: devItem.selectedTarget ? Theme.primaryContainerContent : Theme.surfaceContent
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: devMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: collapseTimer.stop()
                        onClicked: {
                            Preferences.phoneBesideSide = "left"
                            Preferences.phoneBeside = devItem.deviceId
                            AppController.currentDevice = devItem.index
                            if (devItem.online) {
                                Mirror.start(devItem.deviceId)
                            }
                            edgeWin.expanded = false
                        }
                    }
                }
            }

            Button {
                visible: edgeWin.activeLeft
                width: parent.width
                size: "sm"
                variant: "text"
                text: qsTr("Nonaktifkan Air Mouse Kiri")
                onClicked: {
                    Preferences.phoneBeside = ""
                    edgeWin.expanded = false
                }
            }
        }
    }
}
