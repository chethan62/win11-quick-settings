import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3

ColumnLayout {
    id: audioPanel
    property var applet
    readonly property var cfg: applet.cfg
    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing
    visible: cfg.showVolume && cfg.showAudio && applet.hasVolume
        && (applet.sinks.length > 0 || (applet.sources.length > 0 && cfg.showInput))

    Component {
        id: sliderRowComp
        SliderRow { applet: audioPanel.applet }
    }

    PC3.ToolButton {
        Layout.fillWidth: true
        visible: applet.sinks.length > 0
        Accessible.name: i18n("Output device: %1", applet.currentSinkDesc)
        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing
            GlyphIcon {
                source: applet.deviceGlyph(applet.currentSinkIcon)
                breezeName: applet.currentSinkIcon
                iconTheme: cfg.iconTheme
                Layout.preferredWidth: 18; Layout.preferredHeight: 18
            }
            PC3.Label {
                Layout.fillWidth: true
                text: applet.currentSinkDesc || i18n("Output device")
                elide: Text.ElideRight
            }
        }
        QQC.ToolTip.visible: hovered
        QQC.ToolTip.delay: 600
        QQC.ToolTip.text: i18n("Output device: %1", applet.currentSinkDesc)
        onClicked: {
            applet.audioOpen = !applet.audioOpen;
            if (applet.audioOpen) applet.refreshAudio();
        }
    }
    PC3.ToolButton {
        Layout.fillWidth: true
        visible: applet.sources.length > 0 && cfg.showInput
        Accessible.name: i18n("Input device: %1", applet.currentSourceDesc)
        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing
            GlyphIcon {
                source: applet.deviceGlyph(applet.currentSourceIcon)
                breezeName: applet.currentSourceIcon
                iconTheme: cfg.iconTheme
                Layout.preferredWidth: 18; Layout.preferredHeight: 18
            }
            PC3.Label {
                Layout.fillWidth: true
                text: applet.currentSourceDesc || i18n("Input device")
                elide: Text.ElideRight
            }
        }
        QQC.ToolTip.visible: hovered && applet.sources.length > 0
        QQC.ToolTip.delay: 600
        QQC.ToolTip.text: i18n("Input device: %1", applet.currentSourceDesc)
        onClicked: {
            applet.audioOpen = !applet.audioOpen;
            if (applet.audioOpen) applet.refreshAudio();
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: applet.audioOpen
        spacing: 2

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            PC3.Label {
                Layout.fillWidth: true
                text: i18n("Audio devices")
                font.weight: Font.Medium
                elide: Text.ElideRight
            }
            PC3.ToolButton {
                icon.name: "window-close"
                text: i18n("Close")
                display: QQC.AbstractButton.IconOnly
                Accessible.name: i18n("Close audio devices")
                onClicked: applet.audioOpen = false
            }
        }

        PC3.Label {
            visible: applet.sinks.length > 0
            Layout.fillWidth: true
            text: i18n("Output devices")
            font.weight: Font.Medium
        }
        Loader {
            Layout.fillWidth: true
            visible: applet.sinks.length > 0
            sourceComponent: deviceListComp
            onLoaded: {
                item.devices = Qt.binding(() => applet.sinks);
                item.fallbackIcon = "audio-card";
                item.picked.connect(name => applet.setSink(name));
            }
        }

        PC3.Label {
            visible: applet.sources.length > 0
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: i18n("Input devices")
            font.weight: Font.Medium
        }
        Loader {
            Layout.fillWidth: true
            visible: applet.sources.length > 0
            sourceComponent: deviceListComp
            onLoaded: {
                item.devices = Qt.binding(() => applet.sources);
                item.fallbackIcon = "audio-input-microphone";
                item.picked.connect(name => applet.setSource(name));
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            visible: applet.streams.length > 0
            spacing: Kirigami.Units.smallSpacing
            PC3.Label {
                Layout.fillWidth: true
                text: i18n("Applications")
                font.weight: Font.Medium
            }
            PC3.ToolButton {
                text: i18n("Move all")
                Accessible.name: i18n("Move all applications to default output")
                display: QQC.AbstractButton.TextOnly
                onClicked: applet.moveAllApps()
            }
        }
        Repeater {
            model: applet.streams
            delegate: Loader {
                required property var modelData
                Layout.fillWidth: true
                sourceComponent: streamRowComp
                onLoaded: {
                    item.info = Qt.binding(() => modelData);
                    item.devices = Qt.binding(() => applet.sinks);
                    item.deviceIcon = "audio-card";
                    item.deviceLabel = "Output";
                    item.moveRequested.connect((idx, n) => applet.moveStream(idx, n));
                    item.volChanged.connect((idx, v) => applet.setStreamVol(idx, v));
                    item.muteToggled.connect(idx => applet.toggleStreamMute(idx));
                }
            }
        }

        PC3.Label {
            visible: applet.recStreams.length > 0
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: i18n("Recording")
            font.weight: Font.Medium
        }
        Repeater {
            model: applet.recStreams
            delegate: Loader {
                required property var modelData
                Layout.fillWidth: true
                sourceComponent: streamRowComp
                onLoaded: {
                    item.info = Qt.binding(() => modelData);
                    item.devices = Qt.binding(() => applet.sources);
                    item.deviceIcon = "audio-input-microphone";
                    item.deviceLabel = "Input";
                    item.appFallbackIcon = "mic";
                    item.activeIcon = "mic";
                    item.mutedIcon = "mic-off";
                    item.moveRequested.connect((idx, n) => applet.moveRecStream(idx, n));
                    item.volChanged.connect((idx, v) => applet.setRecVol(idx, v));
                    item.muteToggled.connect(idx => applet.toggleRecMute(idx));
                }
            }
        }
    }

    Component {
    id: deviceListComp
    ColumnLayout {
        id: dl
        property var devices: []
        property string fallbackIcon: "audio-card"
        signal picked(string name)
        spacing: 2

        Repeater {
            model: dl.devices
            delegate: Rectangle {
                id: devRow
                required property var modelData
                activeFocusOnTab: true
                Keys.onSpacePressed: dl.picked(devRow.modelData.name)
                Keys.onReturnPressed: dl.picked(devRow.modelData.name)
                Keys.onEnterPressed: dl.picked(devRow.modelData.name)
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 1.8
                radius: Math.min(applet.cornerPx, height / 2)
                border.width: devRow.activeFocus ? 2 : 0
                border.color: Kirigami.Theme.focusColor
                color: devMouse.containsMouse ? applet.tileBgHover
                    : (devRow.modelData.def ? applet.tileBg : "transparent")
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                    anchors.rightMargin: Kirigami.Units.smallSpacing * 4
                    spacing: Kirigami.Units.smallSpacing
                    GlyphIcon {
                        source: applet.deviceGlyph(devRow.modelData.icon || dl.fallbackIcon)
                        breezeName: devRow.modelData.icon || dl.fallbackIcon
                        iconTheme: applet.cfg.iconTheme
                        Layout.preferredWidth: 18; Layout.preferredHeight: 18
                    }
                    PC3.Label {
                        Layout.fillWidth: true
                        text: devRow.modelData.desc
                        elide: Text.ElideRight
                        font.weight: devRow.modelData.def ? Font.Medium : Font.Normal
                    }
                    GlyphIcon {
                        visible: devRow.modelData.def
                        source: "check"
                        iconTheme: applet.cfg.iconTheme
                        Layout.preferredWidth: 14; Layout.preferredHeight: 14
                    }
                }
                Accessible.role: Accessible.Button
                Accessible.name: devRow.modelData.desc
                    + (devRow.modelData.def ? " " + i18n("Default") : "")
                Accessible.focusable: true
                Accessible.focused: devRow.activeFocus
                MouseArea {
                    id: devMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        devRow.forceActiveFocus();
                        dl.picked(devRow.modelData.name);
                    }
                }
                QQC.ToolTip.visible: devMouse.containsMouse
                QQC.ToolTip.delay: 600
                QQC.ToolTip.text: devRow.modelData.desc
            }
        }
    }
    }

    Component {
    id: streamRowComp
    ColumnLayout {
        id: srow
        property var info: ({})
        property var devices: []
        property string deviceIcon: "audio-card"
        property string deviceLabel: "Output"
        property string appFallbackIcon: "music"
        property string activeIcon: "volume"
        property string mutedIcon: "volume-muted"
        signal moveRequested(var idx, string deviceName)
        signal volChanged(var idx, real v)
        signal muteToggled(var idx)
        readonly property var currentDevice: devices.find(x => x.idx === info.sink)
        readonly property string currentDeviceDesc: currentDevice ? currentDevice.desc : ""
        readonly property string currentDeviceIcon: (currentDevice && currentDevice.icon)
            ? currentDevice.icon : deviceIcon
        property bool pickerOpen: false
        spacing: 2

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                visible: srow.info.icon !== ""
                source: srow.info.icon
                Layout.preferredWidth: 18; Layout.preferredHeight: 18
            }
            GlyphIcon {
                visible: srow.info.icon === ""
                source: srow.appFallbackIcon
                iconTheme: applet.cfg.iconTheme
                Layout.preferredWidth: 18; Layout.preferredHeight: 18
            }
            PC3.Label {
                Layout.fillWidth: true
                text: srow.info.app
                elide: Text.ElideRight
                font.weight: Font.Medium
            }
            PC3.ToolButton {
                icon.name: srow.currentDeviceIcon
                display: QQC.AbstractButton.IconOnly
                checked: srow.pickerOpen
                Accessible.name: srow.deviceLabel + ": " + srow.currentDeviceDesc
                QQC.ToolTip.visible: hovered && !srow.pickerOpen
                QQC.ToolTip.delay: 500
                QQC.ToolTip.text: srow.deviceLabel + ": " + srow.currentDeviceDesc
                onClicked: srow.pickerOpen = !srow.pickerOpen
            }
        }
        Loader {
            Layout.fillWidth: true
            visible: srow.pickerOpen
            sourceComponent: deviceListComp
            onLoaded: {
                item.devices = Qt.binding(() => srow.devices);
                item.fallbackIcon = srow.deviceIcon;
                item.picked.connect(name => {
                    srow.moveRequested(srow.info.idx, name);
                    srow.pickerOpen = false;
                });
            }
        }
        Loader {
            Layout.fillWidth: true
            sourceComponent: sliderRowComp
            onLoaded: {
                item.icon = Qt.binding(() => (srow.info && srow.info.mute)
                    ? srow.mutedIcon : srow.activeIcon);
                item.tip = Qt.binding(() => srow.info ? srow.info.app : "");
                item.value = Qt.binding(() => (srow.info && srow.info.mute) ? 0 : (srow.info ? srow.info.vol : 0));
                item.iconClicked.connect(() => srow.muteToggled(srow.info.idx));
                item.userMoved.connect(v => {
                    if (srow.info.mute && v > 0) srow.muteToggled(srow.info.idx);
                    srow.volChanged(srow.info.idx, v);
                });
            }
        }
    }
    }
}
