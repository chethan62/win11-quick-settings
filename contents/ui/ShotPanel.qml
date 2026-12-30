import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: shotPanel
    property var applet
    readonly property var cfg: applet.cfg
    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing
    visible: applet.shotOpen

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        PC3.Label {
            Layout.fillWidth: true
            text: i18n("Take screenshot")
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        PC3.ToolButton {
            text: i18n("Close")
            icon.name: "window-close"
            display: QQC.AbstractButton.IconOnly
            Accessible.name: i18n("Close screenshot options")
            onClicked: applet.shotOpen = false
        }
    }
    Repeater {
        model: [
            { mode: "r", label: i18n("Rectangular region"), icon: "screenshot" },
            { mode: "a", label: i18n("Active window"), icon: "screenshot" },
            { mode: "m", label: i18n("Current screen"), icon: "tv" },
            { mode: "f", label: i18n("Full screen"), icon: "screenshot" }
        ]
        delegate: Rectangle {
            id: shotRow
            required property var modelData
            activeFocusOnTab: true
            Keys.onSpacePressed: applet.takeShot(shotRow.modelData.mode)
            Keys.onReturnPressed: applet.takeShot(shotRow.modelData.mode)
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 1.8
            radius: Math.min(applet.cornerPx, height / 2)
            border.width: shotRow.activeFocus ? 2 : 0
            border.color: Kirigami.Theme.focusColor
            color: shotMouse.containsMouse ? applet.tileBgHover : "transparent"
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                anchors.rightMargin: Kirigami.Units.smallSpacing * 4
                spacing: Kirigami.Units.smallSpacing
                GlyphIcon {
                    source: shotRow.modelData.icon
                    iconTheme: cfg.iconTheme
                    Layout.preferredWidth: 18; Layout.preferredHeight: 18
                }
                PC3.Label {
                    Layout.fillWidth: true
                    text: shotRow.modelData.label
                    elide: Text.ElideRight
                }
            }
            Accessible.role: Accessible.Button
            Accessible.name: shotRow.modelData.label
            Accessible.focusable: true
            Accessible.focused: shotRow.activeFocus
            MouseArea {
                id: shotMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { shotRow.forceActiveFocus(); applet.takeShot(shotRow.modelData.mode); }
            }
        }
    }
}
