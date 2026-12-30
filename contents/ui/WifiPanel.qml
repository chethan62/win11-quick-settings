import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: wifiPanel
    property var applet
    readonly property var cfg: applet.cfg
    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing
    visible: applet.wifiOpen && applet.st.wifi === "1"

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        PC3.Label {
            Layout.fillWidth: true
            text: i18n("Wi-Fi networks")
            font.weight: Font.Medium
            elide: Text.ElideRight
        }
        PC3.ToolButton {
            text: i18n("Turn off")
            Accessible.name: i18n("Turn off Wi-Fi")
            onClicked: {
                applet.wifiOpen = false;
                applet.wifiPendingSsid = "";
                applet.hold("wifi", "0");
                applet.sh("wifioff", applet.refresh);
            }
        }
        PC3.ToolButton {
            text: i18n("Rescan")
            Accessible.name: i18n("Rescan Wi-Fi networks")
            onClicked: applet.refreshWifi()
        }
        PC3.ToolButton {
            icon.name: "window-close"
            text: i18n("Close")
            display: QQC.AbstractButton.IconOnly
            Accessible.name: i18n("Close Wi-Fi networks")
            onClicked: applet.wifiOpen = false
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: applet.wifiPendingSsid !== ""
        PC3.Label {
            Layout.fillWidth: true
            text: i18n("Connect to %1", applet.wifiPendingSsid)
            elide: Text.ElideRight
            font.weight: Font.Medium
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            PC3.TextField {
                id: wifiPassField
                Layout.fillWidth: true
                placeholderText: i18n("Password")
                echoMode: TextInput.Password
                text: applet.wifiPass
                onTextEdited: applet.wifiPass = text
                onAccepted: applet.submitWifiPassword()
            }
            PC3.Button {
                text: i18n("Connect")
                onClicked: applet.submitWifiPassword()
            }
            PC3.Button {
                text: i18n("Cancel")
                onClicked: { applet.wifiPendingSsid = ""; applet.wifiPass = ""; applet.wifiError = ""; }
            }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing
        visible: applet.wifiForgetSsid !== ""
        PC3.Label {
            Layout.fillWidth: true
            text: i18n("Forget %1?", applet.wifiForgetSsid)
            elide: Text.ElideRight
            font.weight: Font.Medium
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            PC3.Button {
                text: i18n("Forget")
                Accessible.name: i18n("Forget %1", applet.wifiForgetSsid)
                onClicked: applet.forgetWifi()
            }
            PC3.Button {
                text: i18n("Cancel")
                onClicked: applet.wifiForgetSsid = ""
            }
        }
    }
    PC3.Label {
        visible: applet.wifiError !== ""
        Layout.fillWidth: true
        text: applet.wifiError
        color: Kirigami.Theme.negativeTextColor
        elide: Text.ElideRight
    }

    ListView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(contentHeight,
            Kirigami.Units.gridUnit * 1.8 * 4 + 2 * 3)
        visible: applet.wifiNets.length > 0
        clip: true
        spacing: 2
        model: applet.wifiNets
        QQC.ScrollBar.vertical: QQC.ScrollBar { policy: QQC.ScrollBar.AsNeeded }
        delegate: Rectangle {
            id: netRow
            required property var modelData
            width: ListView.view ? ListView.view.width : 0
            height: Kirigami.Units.gridUnit * 1.8
            radius: Math.min(applet.cornerPx, height / 2)
            color: netMouse.containsMouse ? applet.tileBgHover
                : (netRow.modelData.inuse ? applet.tileBg : "transparent")
            Accessible.role: Accessible.Button
            Accessible.name: netRow.modelData.ssid
                + (netRow.modelData.inuse ? " " + i18n("Connected") : netRow.modelData.saved ? " " + i18n("Saved") : "")
            Accessible.focusable: true
            MouseArea {
                id: netMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: applet.connectWifi(netRow.modelData)
            }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                // keep the forget button clear of the ListView scrollbar overlay
                anchors.rightMargin: Kirigami.Units.smallSpacing * 2 + 12
                spacing: Kirigami.Units.smallSpacing
                GlyphIcon {
                    source: netRow.modelData.signal >= 75 ? "wifi-100"
                        : netRow.modelData.signal >= 50 ? "wifi-75"
                        : netRow.modelData.signal >= 25 ? "wifi-50" : "wifi-25"
                    iconTheme: cfg.iconTheme
                    Layout.preferredWidth: 18; Layout.preferredHeight: 18
                }
                PC3.Label {
                    Layout.fillWidth: true
                    text: netRow.modelData.ssid
                    elide: Text.ElideRight
                    font.weight: netRow.modelData.inuse ? Font.Medium : Font.Normal
                }
                PC3.Label {
                    visible: netRow.modelData.inuse || netRow.modelData.saved
                    text: netRow.modelData.inuse ? i18n("Connected") : i18n("Saved")
                    opacity: 0.75
                }
                GlyphIcon {
                    visible: netRow.modelData.secured && !netRow.modelData.saved
                    source: "lock"
                    iconTheme: cfg.iconTheme
                    Layout.preferredWidth: 14; Layout.preferredHeight: 14
                    opacity: 0.75
                }
                Item {
                    id: forgetBtn
                    visible: netRow.modelData.known || netRow.modelData.inuse
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: i18n("Forget %1", netRow.modelData.ssid)
                    Accessible.focusable: true
                    Layout.preferredWidth: 22; Layout.preferredHeight: 22
                    Keys.onSpacePressed: applet.wifiForgetSsid = netRow.modelData.ssid
                    Keys.onReturnPressed: applet.wifiForgetSsid = netRow.modelData.ssid
                    Rectangle {
                        anchors.fill: parent; radius: 4
                        color: Kirigami.Theme.textColor
                        opacity: forgetMouse.containsMouse ? 0.12 : 0
                        border.width: forgetBtn.activeFocus ? 1 : 0
                        border.color: Kirigami.Theme.focusColor
                    }
                    GlyphIcon {
                        anchors.centerIn: parent; source: "close"; iconTheme: cfg.iconTheme
                        width: 14; height: 14; opacity: 0.8
                    }
                    MouseArea {
                        id: forgetMouse
                        anchors.fill: parent; hoverEnabled: true
                        onClicked: applet.wifiForgetSsid = netRow.modelData.ssid
                    }
                }
            }
            QQC.ToolTip.visible: netMouse.containsMouse && !forgetMouse.containsMouse
            QQC.ToolTip.delay: 600
            QQC.ToolTip.text: netRow.modelData.inuse ? i18n("Click to disconnect")
                : netRow.modelData.saved ? i18n("Connect using saved profile")
                : i18n("Click to connect")
        }
    }
    PC3.Label {
        visible: applet.wifiNets.length === 0
        text: applet.wifiBusy ? i18n("Scanning…") : i18n("No Wi-Fi networks found")
        opacity: 0.75
    }
}
