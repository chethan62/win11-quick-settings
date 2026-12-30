import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

GridLayout {
    property var applet
    readonly property var cfg: applet.cfg
    Layout.fillWidth: true
    columns: Math.max(1, applet.cfg.columns)
    columnSpacing: applet.cfg.spacing
    rowSpacing: applet.cfg.spacing
    Repeater {
        model: applet.tiles
        delegate: tileComp
    }


    Component {
        id: tileComp
        Rectangle {
            id: tile
            readonly property var info: modelData
    
            Accessible.role: Accessible.Button
            Accessible.name: tile.info.label + (tile.info.sub ? " · " + tile.info.sub : "")
            Accessible.checkable: true
            Accessible.checked: tile.info.active === true
            Accessible.focusable: true
            Accessible.focused: tile.activeFocus
            activeFocusOnTab: true
            Keys.onSpacePressed: applet.act(tile.info.key)
            Keys.onReturnPressed: applet.act(tile.info.key)
            Keys.onEnterPressed: applet.act(tile.info.key)
            readonly property bool pill: applet.cfg.tileStyle === 1
            // Two-line Win11 label needs ~70 px of tile; shorter tiles keep the
            // old single-line label so nothing clips.
            readonly property bool twoLine: !pill && !!(info.sub && String(info.sub).length > 0) && applet.tileHeightPx >= 70
            readonly property color fg: info.active ? applet.activeFg : Kirigami.Theme.textColor
            Layout.fillWidth: true
            Layout.preferredWidth: 10
            Layout.preferredHeight: applet.tileHeightPx
            clip: true
            radius: pill ? height / 2 : Math.min(applet.cornerPx, height / 2)
            color: {
                if (info.active) {
                    return tma.pressed ? Qt.darker(applet.accent, 1.1)
                        : tma.containsMouse ? applet.activeBgHover : applet.activeBg;
                }
                return tma.pressed ? applet.tileBgPress
                    : tma.containsMouse ? applet.tileBgHover : applet.tileBg;
            }
            border.width: tile.activeFocus ? 2 : 1
            border.color: tile.activeFocus ? Kirigami.Theme.focusColor : (info.active
                ? applet.alpha(applet.activeFg, tma.containsMouse ? 0.34 : 0.16)
                : applet.alpha(Kirigami.Theme.textColor, tma.containsMouse ? 0.18 : 0.12))
            scale: tma.pressed ? 0.975 : 1
    
            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: tile.pill ? 8 : 9
                anchors.rightMargin: tile.pill ? 8 : 9
                anchors.topMargin: tile.pill ? 8 : (tile.twoLine ? 8 : 9)
                anchors.bottomMargin: tile.pill ? 8 : (tile.twoLine ? 7 : 9)
                spacing: (tile.pill || tile.twoLine) ? 0 : 2
    
                GlyphIcon {
                    source: tile.info.icon
                    iconTheme: applet.cfg.iconTheme
                    color: tile.fg
                    Layout.preferredWidth: applet.tileIconPx
                    Layout.preferredHeight: applet.tileIconPx
                    Layout.alignment: tile.pill ? Qt.AlignHCenter | Qt.AlignTop : Qt.AlignLeft | Qt.AlignTop
                }
                Item { visible: !tile.pill; Layout.fillHeight: true }
                PC3.Label {
                    // Win11 tiles put the app name on line 1 and the detail on line 2;
                    // short tiles fall back to one line (Wi-Fi shows the SSID).
                    text: tile.twoLine ? tile.info.label
                        : (tile.info.key === "wifi" && tile.info.sub ? tile.info.sub : tile.info.label)
                    color: tile.fg
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    font.weight: tile.twoLine ? Font.Medium : Font.Normal
                    elide: Text.ElideRight
                    horizontalAlignment: tile.pill ? Text.AlignHCenter : Text.AlignLeft
                    Layout.fillWidth: true
                    Layout.alignment: tile.pill ? Qt.AlignHCenter | Qt.AlignVCenter : Qt.AlignLeft | Qt.AlignBottom
                }
                PC3.Label {
                    visible: tile.twoLine
                    text: tile.info.sub ?? ""
                    color: tile.fg
                    opacity: 0.7
                    font.pointSize: Math.max(7, Kirigami.Theme.smallFont.pointSize - 1)
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignLeft
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignLeft | Qt.AlignBottom
                }
            }
            MouseArea {
                id: tma
                anchors.fill: parent
                hoverEnabled: true
                onClicked: applet.act(tile.info.key)
            }
            QQC.ToolTip.visible: tma.containsMouse && !tma.pressed
            QQC.ToolTip.delay: 700
            QQC.ToolTip.text: tile.info.sub ? tile.info.label + " · " + tile.info.sub : tile.info.label
        }
    }
}
