import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

Flow {
    property var applet
    readonly property var cfg: applet.cfg
    Layout.fillWidth: true
    Layout.preferredHeight: childrenRect.height
    spacing: 4
    visible: applet.cfg.showTray && applet.trayItems.length > 0

    Repeater {
        model: applet.trayItems
        delegate:                        Rectangle {
            id: trayIcon
            readonly property var item: modelData
            readonly property int isz: Math.round(applet.cfg.tileIconSize * 0.85 * applet.dpiScale)
            readonly property int pad: Math.round(8 * applet.dpiScale)
            width: isz + pad * 2; height: isz + pad * 2
            radius: Math.round(6 * applet.dpiScale)
            color: tma.containsMouse ? applet.tileBgHover : applet.alpha(Kirigami.Theme.textColor, 0.04)
            Accessible.role: Accessible.Button
            Accessible.name: String(trayIcon.item.title || "")
            Accessible.focusable: true
            Accessible.focused: trayIcon.activeFocus
            activeFocusOnTab: true
            Keys.onSpacePressed: applet.activateTray(trayIcon.item, Qt.LeftButton, 0, 0)
            Keys.onReturnPressed: applet.activateTray(trayIcon.item, Qt.LeftButton, 0, 0)
            border.width: trayIcon.activeFocus ? 2 : 0
            border.color: Kirigami.Theme.focusColor
            Kirigami.Icon {
                anchors.centerIn: parent
                source: String(trayIcon.item.icon).charAt(0) === "/" ? "file://" + trayIcon.item.icon : trayIcon.item.icon
                width: trayIcon.isz; height: trayIcon.isz
            }
            MouseArea {
                id: tma
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => applet.activateTray(trayIcon.item, mouse.button, 0, 0)
            }
            QQC.ToolTip.visible: tma.containsMouse && String(trayIcon.item.title || "") !== ""
            QQC.ToolTip.delay: 600
            QQC.ToolTip.text: trayIcon.item.title || ""
        }
    }
}
