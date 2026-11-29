// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Window
import app.nectarlink

// Small floating left-edge indicator for Air Mouse / Pointer Flow platform switching.
// Collapsed to a slim edge pill; expands on hover or click to pick the target platform.
Window {
    id: edgeWin

    title: qsTr("LinkHub One Mouse Portal")
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    // Only visible when One Mouse & Keyboard is enabled; disappears completely when turned off.
    visible: DeviceList.count > 0 && activeLeft && !capturing

    property bool expanded: false
    readonly property bool capturing: Mirror.airMouseDevice.length > 0
    readonly property string capturingDeviceId: Mirror.airMouseDevice
    readonly property string capturingDeviceName: {
        if (!capturing) return ""
        const row = DeviceList.rowOf(Mirror.airMouseDevice)
        return row >= 0 ? DeviceList.deviceNameAt(row) : ""
    }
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

    width: expanded ? 256 : 12
    height: expanded ? Math.min(380, Math.max(200, 112 + DeviceList.count * 44)) : Math.min(280, Math.max(140, Math.round(areaH * 0.34)))
    x: areaX
    y: areaY + Math.round((areaH - height) / 2)

    Timer {
        id: collapseTimer
        interval: 320
        onTriggered: edgeWin.expanded = false
    }

    // Cooldown after returning from the remote PC so the cursor doesn't immediately re-enter.
    Timer {
        id: reenterCooldown
        interval: 650
    }

    // Automatic portal entry: hovering the left-edge portal strip seamlessly moves the cursor into the target PC.
    Timer {
        id: portalEnterTimer
        interval: 90
        onTriggered: {
            if (!edgeWin.expanded && edgeWin.activeLeft && !edgeWin.capturing && !reenterCooldown.running) {
                Mirror.startAirMouse(Preferences.phoneBeside)
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onEntered: {
            collapseTimer.stop()
            if (!edgeWin.expanded && edgeWin.activeLeft && !reenterCooldown.running) {
                portalEnterTimer.restart()
            }
        }
        onExited: {
            portalEnterTimer.stop()
            collapseTimer.restart()
        }
        onClicked: (mouse) => {
            portalEnterTimer.stop()
            if (mouse.button === Qt.RightButton || edgeWin.expanded) {
                edgeWin.expanded = !edgeWin.expanded
            } else {
                edgeWin.expanded = true
            }
        }
    }

    // Collapsed slim left-edge portal strip (hover to cross into the target PC; right-click or click to switch/hide)
    Rectangle {
        visible: !edgeWin.expanded
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 7
        height: parent.height
        radius: 3.5
        color: Theme.primary
        opacity: reenterCooldown.running ? 0.35 : 0.88
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.35)

        Rectangle {
            anchors.centerIn: parent
            width: 3
            height: 36
            radius: 1.5
            color: Theme.primaryContent
            opacity: 0.92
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
                                Mirror.startAirMouse(devItem.deviceId)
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
                variant: "tonal"
                text: qsTr("Matikan & Sembunyikan Panel")
                onClicked: {
                    Preferences.phoneBeside = ""
                    Mirror.stopAirMouse()
                    edgeWin.expanded = false
                }
            }
        }
    }

    // One Mouse & Keyboard (cross-OS extend) capture overlay: forwards mouse & keyboard directly to the target OS without screen mirroring.
    Window {
        id: airMouseCapture
        visible: edgeWin.capturing
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
        visibility: edgeWin.capturing ? Window.FullScreen : Window.Hidden
        color: Qt.rgba(0.04, 0.08, 0.14, 0.06)
        title: qsTr("LinkHub One Mouse & Keyboard")

        onVisibleChanged: {
            if (visible) {
                captureMouse.hasLast = false
                captureFocusItem.forceActiveFocus()
            }
        }

        Item {
            id: captureFocusItem
            anchors.fill: parent
            focus: true

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) {
                    reenterCooldown.restart()
                    Mirror.stopAirMouse()
                    event.accepted = true
                    return
                }
                const target = edgeWin.capturingDeviceId
                if (!target) return
                let mods = 0
                if (event.modifiers & Qt.ControlModifier) mods |= 1
                if (event.modifiers & Qt.AltModifier) mods |= 2
                if (event.modifiers & Qt.ShiftModifier) mods |= 4
                if (event.modifiers & Qt.MetaModifier) mods |= 8

                let keyName = ""
                if (event.key === Qt.Key_Backspace) keyName = "backspace"
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) keyName = "enter"
                else if (event.key === Qt.Key_Tab) keyName = "tab"
                else if (event.key === Qt.Key_Left) keyName = "left"
                else if (event.key === Qt.Key_Right) keyName = "right"
                else if (event.key === Qt.Key_Up) keyName = "up"
                else if (event.key === Qt.Key_Down) keyName = "down"
                else if (event.key === Qt.Key_Delete) keyName = "delete"
                else if (event.key === Qt.Key_Home) keyName = "home"
                else if (event.key === Qt.Key_End) keyName = "end"
                else if (event.key === Qt.Key_PageUp) keyName = "pageup"
                else if (event.key === Qt.Key_PageDown) keyName = "pagedown"
                else if (event.key === Qt.Key_Space) keyName = "space"
                else if ((mods & 1) || (mods & 2) || (mods & 8)) {
                    if (event.key >= Qt.Key_A && event.key <= Qt.Key_Z) {
                        keyName = String.fromCharCode(97 + (event.key - Qt.Key_A))
                    } else if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) {
                        keyName = String.fromCharCode(48 + (event.key - Qt.Key_0))
                    }
                }
                if (keyName.length > 0) {
                    Mirror.sendRemoteKey(target, keyName, mods)
                    event.accepted = true
                } else if (event.text && event.text.length > 0) {
                    Mirror.sendRemoteText(target, event.text)
                    event.accepted = true
                }
            }

            MouseArea {
                id: captureMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.BlankCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                property bool hasLast: false
                property real lastX: 0
                property real lastY: 0

                onPositionChanged: (mouse) => {
                    if (mouse.x >= width - 4) {
                        reenterCooldown.restart()
                        Mirror.stopAirMouse()
                        return
                    }
                    if (!hasLast) {
                        lastX = mouse.x
                        lastY = mouse.y
                        hasLast = true
                        return
                    }
                    const dx = (mouse.x - lastX) * 1.75
                    const dy = (mouse.y - lastY) * 1.75
                    lastX = mouse.x
                    lastY = mouse.y
                    if (Math.abs(dx) > 0.01 || Math.abs(dy) > 0.01) {
                        Mirror.sendRemoteMove(edgeWin.capturingDeviceId, dx, dy)
                    }
                }
                onPressed: (mouse) => {
                    const btn = mouse.button === Qt.RightButton ? 2 : (mouse.button === Qt.MiddleButton ? 3 : 1)
                    Mirror.sendRemoteButton(edgeWin.capturingDeviceId, btn, true)
                }
                onReleased: (mouse) => {
                    const btn = mouse.button === Qt.RightButton ? 2 : (mouse.button === Qt.MiddleButton ? 3 : 1)
                    Mirror.sendRemoteButton(edgeWin.capturingDeviceId, btn, false)
                }
                onWheel: (wheel) => {
                    // Support both high-resolution touchpad 2-finger gestures (pixelDelta) and mouse wheel (angleDelta)
                    const sx = wheel.pixelDelta.x !== 0 ? (wheel.pixelDelta.x / 24.0) : (wheel.angleDelta.x / 120.0)
                    const sy = wheel.pixelDelta.y !== 0 ? (wheel.pixelDelta.y / 24.0) : (wheel.angleDelta.y / 120.0)
                    if (Math.abs(sx) > 0.001 || Math.abs(sy) > 0.001) {
                        Mirror.sendRemoteScroll(edgeWin.capturingDeviceId, sx, sy)
                    }
                }
            }

            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: 14
                anchors.horizontalCenter: parent.horizontalCenter
                width: pillRow.implicitWidth + 24
                height: 36
                radius: 18
                color: Qt.rgba(0.06, 0.11, 0.18, 0.92)
                border.width: 1
                border.color: Theme.primary

                Row {
                    id: pillRow
                    anchors.centerIn: parent
                    spacing: 10
                    Rectangle {
                        width: 8; height: 8; radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.primary
                    }
                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "bodySmall"
                        color: "white"
                        text: qsTr("One Mouse & Keyboard → %1 · Geser ke tepi kanan atau tekan Esc untuk kembali").arg(edgeWin.capturingDeviceName)
                    }
                    Button {
                        anchors.verticalCenter: parent.verticalCenter
                        size: "sm"
                        variant: "tonal"
                        text: qsTr("Keluar")
                        onClicked: Mirror.stopAirMouse()
                    }
                }
            }
        }
    }
}
