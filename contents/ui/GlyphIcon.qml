import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami

// Theme-aware icon: bundled Fluent (Windows 11) or Lucide glyphs, or the
// system Breeze icon when iconTheme == 1. Bundled SVGs are tinted with
// MultiEffect so they follow the active foreground color like symbolic icons.
Item {
    id: root
    property string source: ""        // logical glyph key, e.g. "wifi-100"
    property int iconTheme: 0         // 0 Fluent, 1 Breeze, 2 Lucide
    property string breezeName: ""    // optional Breeze icon override
    property color color: Kirigami.Theme.textColor
    implicitWidth: 24
    implicitHeight: 24

    readonly property bool _svg: iconTheme !== 1
    readonly property var _breeze: {"wifi-off":"network-wireless-0","wifi-25":"network-wireless-25","wifi-50":"network-wireless-50","wifi-75":"network-wireless-75","wifi-100":"network-wireless-100","ethernet":"network-wired-activated","airplane":"network-flightmode-on","bluetooth":"network-bluetooth","night-light":"redshift-status-on-symbolic","sun":"weather-clear-symbolic","moon":"weather-clear-night-symbolic","battery-saver":"battery-020-symbolic","bell":"notifications","bell-off":"notifications-disabled","mic":"audio-input-microphone","mic-off":"audio-input-microphone","screenshot":"camera-photo","brightness":"brightness-high","volume":"audio-speakers","volume-muted":"audio-volume-muted","headphones":"audio-headphones","speaker":"audio-speakers","tv":"video-display","audio-card":"audio-card","music":"audio-x-generic-symbolic","check":"checkmark","close":"window-close","chevron-up":"arrow-up","chevron-down":"arrow-down","chevron-left":"arrow-left","chevron-right":"arrow-right","lock":"object-locked","settings":"configure","power":"system-shutdown","battery-low":"battery-020-symbolic","battery-mid":"battery-050-symbolic","battery-high":"battery-080-symbolic","battery-full":"battery-100-symbolic","battery-charging":"battery-100-charging-symbolic"}

    Kirigami.Icon {
        anchors.fill: parent
        visible: !root._svg
        source: root.breezeName !== "" ? root.breezeName : (root._breeze[root.source] || root.source)
        color: root.color
    }
    Image {
        id: img
        anchors.fill: parent
        visible: false
        source: root._svg && root.source !== ""
            ? Qt.resolvedUrl("../icons/" + (root.iconTheme === 2 ? "lucide" : "fluent") + "/" + root.source + ".svg")
            : ""
        sourceSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
    }
    MultiEffect {
        anchors.fill: parent
        visible: root._svg
        source: img
        colorization: 1.0
        colorizationColor: root.color
    }
}
