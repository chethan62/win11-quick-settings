import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: powerPanel
    property var applet
    readonly property var cfg: applet.cfg
    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing
    visible: applet.powerOpen && applet.st.saverhw === "1" && applet.profiles.length > 0

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        PC3.Label {
            Layout.fillWidth: true
            text: i18n("Power mode")
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        PC3.ToolButton {
            text: i18n("Close")
            icon.name: "window-close"
            display: QQC.AbstractButton.IconOnly
            Accessible.name: i18n("Close power modes")
            onClicked: applet.powerOpen = false
        }
    }
    Repeater {
        model: applet.profiles
        delegate: Rectangle {
            id: profRow
            required property var modelData
            activeFocusOnTab: true
            Keys.onSpacePressed: applet.setProfile(profRow.modelData.name)
            Keys.onReturnPressed: applet.setProfile(profRow.modelData.name)
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 1.8
            radius: Math.min(applet.cornerPx, height / 2)
            border.width: profRow.activeFocus ? 2 : 0
            border.color: Kirigami.Theme.focusColor
            color: profMouse.containsMouse ? applet.tileBgHover
                : (profRow.modelData.active ? applet.tileBg : "transparent")
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                anchors.rightMargin: Kirigami.Units.smallSpacing * 4
                spacing: Kirigami.Units.smallSpacing
                GlyphIcon {
                    source: applet.profileGlyph(profRow.modelData.name)
                    iconTheme: cfg.iconTheme
                    Layout.preferredWidth: 18; Layout.preferredHeight: 18
                }
                PC3.Label {
                    Layout.fillWidth: true
                    text: applet.profileLabel(profRow.modelData.name)
                    elide: Text.ElideRight
                    font.weight: profRow.modelData.active ? Font.Medium : Font.Normal
                }
                GlyphIcon {
                    visible: profRow.modelData.active
                    source: "check"
                    iconTheme: cfg.iconTheme
                    Layout.preferredWidth: 14; Layout.preferredHeight: 14
                }
            }
            Accessible.role: Accessible.Button
            Accessible.name: applet.profileLabel(profRow.modelData.name)
                + (profRow.modelData.active ? " " + i18n("Active") : "")
            Accessible.focusable: true
            Accessible.focused: profRow.activeFocus
            MouseArea {
                id: profMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { profRow.forceActiveFocus(); applet.setProfile(profRow.modelData.name); }
            }
        }
    }
}
