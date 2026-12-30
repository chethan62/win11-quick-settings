import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami

RowLayout {
    id: row
    property var applet
    property string icon: ""
    property string tip: ""
    property real value: 0
    property real minimum: 0
    signal userMoved(real v)
    signal iconClicked()
    spacing: Kirigami.Units.smallSpacing

    Item {
        id: muteBtn
        implicitWidth: Math.round(30 * applet.dpiScale); implicitHeight: Math.round(30 * applet.dpiScale)
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: row.tip
        Accessible.focusable: true
        Accessible.focused: muteBtn.activeFocus
        Keys.onSpacePressed: row.iconClicked()
        Keys.onReturnPressed: row.iconClicked()
        Keys.onEnterPressed: row.iconClicked()
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: Kirigami.Theme.textColor
            opacity: sma.pressed ? 0.16 : sma.containsMouse ? 0.10 : 0
            border.width: muteBtn.activeFocus ? 2 : 0
            border.color: Kirigami.Theme.focusColor
        }
        GlyphIcon {
            anchors.centerIn: parent; source: row.icon; iconTheme: applet.cfg.iconTheme
            width: Math.round(18 * applet.dpiScale); height: Math.round(18 * applet.dpiScale)
        }
        MouseArea {
            id: sma; anchors.fill: parent; hoverEnabled: true
            onClicked: { muteBtn.forceActiveFocus(); row.iconClicked(); }
        }
    }
    T.Slider {
        id: sl
        Layout.fillWidth: true
        Accessible.name: row.tip
        from: 0; to: 1
        live: true
        hoverEnabled: true
        wheelEnabled: true
        stepSize: 0.01
        padding: 6
        implicitWidth: 200
        implicitHeight: 26
        Binding on value { when: !sl.pressed; value: row.value }
        onMoved: row.userMoved(Math.max(row.minimum, sl.value))
        QQC.ToolTip.visible: sl.pressed || sl.hovered
        QQC.ToolTip.delay: 250
        QQC.ToolTip.text: Math.round(sl.value * 100) + "%"

        background: Item {
            x: sl.leftPadding
            y: sl.topPadding
            width: sl.availableWidth
            height: sl.availableHeight
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 4; radius: 2
                color: applet.sliderBg
                Rectangle {
                    width: sl.handle.x - sl.leftPadding + sl.handle.width / 2
                    height: parent.height; radius: parent.radius
                    color: applet.accent
                }
            }
        }
        handle: Rectangle {
            readonly property bool hot: sl.pressed || sl.hovered
            x: sl.leftPadding + sl.visualPosition * (sl.availableWidth - width)
            y: sl.topPadding + sl.availableHeight / 2 - height / 2
            implicitWidth: hot ? 20 : 16; implicitHeight: implicitWidth; radius: width / 2
            color: applet.accent
            border.width: 2
            border.color: applet.alpha(applet.activeFg, 0.55)
        }
    }
}
