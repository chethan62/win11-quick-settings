import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

Item {
    id: ib
    property var applet
    property string icon: ""
    property string tip: ""
    signal clicked()
    implicitWidth: Math.round(30 * applet.dpiScale); implicitHeight: Math.round(30 * applet.dpiScale)
    Accessible.role: Accessible.Button
    Accessible.name: ib.tip
    Accessible.focusable: true
    Accessible.focused: ib.activeFocus
    activeFocusOnTab: true
    Keys.onSpacePressed: ib.clicked()
    Keys.onReturnPressed: ib.clicked()
    Rectangle {
        anchors.fill: parent; anchors.margins: 1; radius: 6
        color: Kirigami.Theme.textColor
        opacity: ibma.pressed ? 0.16 : ibma.containsMouse ? 0.10 : 0
        border.width: ib.activeFocus ? 2 : 0
        border.color: Kirigami.Theme.focusColor
    }
    GlyphIcon {
        anchors.centerIn: parent; source: ib.icon; iconTheme: applet.cfg.iconTheme
        width: Math.round(18 * applet.dpiScale); height: Math.round(18 * applet.dpiScale)
        scale: ibma.pressed ? 0.92 : 1
    }
    MouseArea { id: ibma; anchors.fill: parent; hoverEnabled: true; onClicked: ib.clicked() }
    QQC.ToolTip.visible: ibma.containsMouse && ib.tip !== ""
    QQC.ToolTip.delay: 500
    QQC.ToolTip.text: ib.tip
}
