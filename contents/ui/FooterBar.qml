import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: footer
    property var applet
    readonly property var cfg: applet.cfg
    Layout.fillWidth: true
    visible: cfg.showFooter
    spacing: cfg.spacing

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        visible: applet.cfg.showFooter
        color: Kirigami.Theme.textColor
        opacity: 0.08
    }
    RowLayout {
        Layout.fillWidth: true
        visible: applet.cfg.showFooter
        spacing: Kirigami.Units.smallSpacing
    
        GlyphIcon {
            readonly property bool bat: applet.hasBattery
            source: bat ? applet.batteryIcon : applet.netIcon
            iconTheme: applet.cfg.iconTheme
            Layout.preferredWidth: Math.round(18 * applet.dpiScale)
            Layout.preferredHeight: Math.round(18 * applet.dpiScale)
            Layout.leftMargin: Kirigami.Units.smallSpacing
        }
        PC3.Label {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            elide: Text.ElideRight
            opacity: 0.85
            font.weight: Font.Medium
            text: applet.hasBattery
                ? applet.st.bat + "%" + (applet.st.charging === "1" ? "  ·  " + i18n("Charging") : "")
                : (applet.netName || i18n("Not connected"))
        }
        IconButton {
            applet: footer.applet
            icon: "settings"
            tip: i18n("System Settings")
            onClicked: { applet.expanded = false; applet.sh("launch systemsettings"); }
        }
        IconButton {
            applet: footer.applet
            icon: "power"
            tip: i18n("Power")
            onClicked: { applet.expanded = false; applet.sh("logout"); }
        }
    }
}
