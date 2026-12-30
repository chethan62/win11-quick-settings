import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: btPanel
    property var applet
    readonly property var cfg: applet.cfg
    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing
    visible: applet.btOpen && applet.st.bt === "1"

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        PC3.Label {
            Layout.fillWidth: true
            text: i18n("Bluetooth devices")
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        PC3.ToolButton {
            text: i18n("Turn off")
            Accessible.name: i18n("Turn off Bluetooth")
            onClicked: {
                applet.btOpen = false;
                applet.hold("bt", "0");
                applet.sh("bt off", applet.refresh);
            }
        }
        PC3.ToolButton {
            text: applet.btScanning ? i18n("Scanning…") : i18n("Scan")
            Accessible.name: i18n("Scan for Bluetooth devices")
            enabled: !applet.btScanning
            onClicked: applet.startBtScan()
        }
        PC3.ToolButton {
            icon.name: "window-close"
            text: i18n("Close")
            display: QQC.AbstractButton.IconOnly
            Accessible.name: i18n("Close Bluetooth devices")
            onClicked: applet.btOpen = false
        }
    }
    PC3.Label {
        visible: applet.btError !== ""
        Layout.fillWidth: true
        text: applet.btError
        color: Kirigami.Theme.negativeTextColor
        elide: Text.ElideRight
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        visible: applet.btDevices.length > 0
        Repeater {
            model: applet.btDevices
            delegate: Rectangle {
            id: btRow
            required property var modelData
            activeFocusOnTab: true
            Keys.onSpacePressed: applet.connectBt(btRow.modelData)
            Keys.onReturnPressed: applet.connectBt(btRow.modelData)
            Keys.onEnterPressed: applet.connectBt(btRow.modelData)
            Layout.fillWidth: true
            height: Kirigami.Units.gridUnit * 1.8
            radius: Math.min(applet.cornerPx, height / 2)
            border.width: btRow.activeFocus ? 2 : 0
            border.color: Kirigami.Theme.focusColor
            color: btMouse.containsMouse ? applet.tileBgHover
                : (btRow.modelData.conn ? applet.tileBg : "transparent")
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                anchors.rightMargin: Kirigami.Units.smallSpacing * 4
                spacing: Kirigami.Units.smallSpacing
                GlyphIcon {
                    source: "bluetooth"
                    iconTheme: cfg.iconTheme
                    Layout.preferredWidth: 18; Layout.preferredHeight: 18
                }
                PC3.Label {
                    Layout.fillWidth: true
                    text: btRow.modelData.name
                    elide: Text.ElideRight
                    font.weight: btRow.modelData.conn ? Font.Medium : Font.Normal
                }
                PC3.Label {
                    text: btRow.modelData.conn ? i18n("Connected")
                        : btRow.modelData.paired ? i18n("Paired") : i18n("Available")
                    opacity: 0.75
                }
            }
            Accessible.role: Accessible.Button
            Accessible.name: btRow.modelData.name + " " + (btRow.modelData.conn
                ? i18n("Connected") : btRow.modelData.paired ? i18n("Paired") : i18n("Available"))
            Accessible.focusable: true
            Accessible.focused: btRow.activeFocus
            MouseArea {
                id: btMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { btRow.forceActiveFocus(); applet.connectBt(btRow.modelData); }
            }
            }
        }
    }
    PC3.Label {
        visible: applet.btDevices.length === 0
        text: applet.btScanning ? i18n("Scanning…") : i18n("No Bluetooth devices found")
        opacity: 0.75
    }
}
