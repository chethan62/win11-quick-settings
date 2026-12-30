import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    property alias cfg_tileStyle: tileStyle.currentIndex
    property alias cfg_iconTheme: iconTheme.currentIndex
    property alias cfg_compactIconSize: compactIconSize.value
    property alias cfg_tileIconSize: tileIconSize.value
    property alias cfg_tileHeight: tileHeight.value
    property alias cfg_columns: columns.value
    property alias cfg_spacing: spacing.value
    property alias cfg_cornerRadius: cornerRadius.value
    property alias cfg_popupWidth: popupWidth.value
    property alias cfg_showBrightness: showBrightness.checked
    property alias cfg_showVolume: showVolume.checked
    property alias cfg_showAudio: showAudio.checked
    property alias cfg_showInput: showInput.checked
    property alias cfg_showMic: showMic.checked
    property alias cfg_showTray: showTray.checked
    property alias cfg_showFooter: showFooter.checked
    property alias cfg_darkScheme: darkScheme.text
    property alias cfg_lightScheme: lightScheme.text

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: tileStyle
            Kirigami.FormData.label: i18n("Tile style:")
            model: [i18n("Windows 11 tiles"), i18n("Pills")]
        }
        QQC2.ComboBox {
            id: iconTheme
            Kirigami.FormData.label: i18n("Icon theme:")
            model: [i18n("Windows 11 (Fluent)"), i18n("KDE Breeze"), i18n("Lucide")]
        }
        QQC2.SpinBox {
            id: compactIconSize
            Kirigami.FormData.label: i18n("Panel icon size:")
            from: 14
            to: 40
        }
        QQC2.SpinBox {
            id: tileIconSize
            Kirigami.FormData.label: i18n("Tile icon size:")
            from: 16
            to: 48
        }
        QQC2.SpinBox {
            id: tileHeight
            Kirigami.FormData.label: i18n("Tile height:")
            from: 40
            to: 96
        }
        QQC2.SpinBox {
            id: columns
            Kirigami.FormData.label: i18n("Tile columns:")
            from: 1
            to: 6
        }
        QQC2.SpinBox {
            id: spacing
            Kirigami.FormData.label: i18n("Spacing:")
            from: 0
            to: 30
        }
        QQC2.SpinBox {
            id: cornerRadius
            Kirigami.FormData.label: i18n("Corner radius:")
            from: 0
            to: 29
        }
        QQC2.SpinBox {
            id: popupWidth
            Kirigami.FormData.label: i18n("Popup width:")
            from: 260
            to: 700
            stepSize: 10
        }

        Item { Kirigami.FormData.isSection: true }
        QQC2.CheckBox {
            id: showBrightness
            text: i18n("Show brightness slider")
        }
        QQC2.CheckBox {
            id: showVolume
            text: i18n("Show volume slider")
        }
        QQC2.CheckBox {
            id: showMic
            text: i18n("Show microphone slider")
        }
        QQC2.CheckBox {
            id: showAudio
            text: i18n("Show audio devices and mixer")
        }
        QQC2.CheckBox {
            id: showInput
            text: i18n("Show microphone input button")
        }
        QQC2.CheckBox {
            id: showTray
            text: i18n("Show tray app icons")
        }
        QQC2.CheckBox {
            id: showFooter
            text: i18n("Show footer")
        }

        Item { Kirigami.FormData.isSection: true }
        QQC2.TextField {
            id: darkScheme
            Kirigami.FormData.label: i18n("Dark color scheme:")
        }
        QQC2.TextField {
            id: lightScheme
            Kirigami.FormData.label: i18n("Light color scheme:")
        }
    }
}
