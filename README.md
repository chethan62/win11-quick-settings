# Win11 Quick Settings

![Quick Settings flyout](docs/quick-settings.png)

Windows 11-style system tray + quick-settings flyout for KDE Plasma 6.

- **Panel**: wifi / volume / battery icons + overflow chevron (click = flyout, wheel = volume).
- **Flyout**: 3x3 tiles (Wi-Fi, Bluetooth, Airplane mode, Night light, Dark mode,
  Power saver, Do not disturb, Microphone, Screenshot), brightness + volume sliders,
  app tray icons (left click = activate, right click = dbusmenu context menu),
  battery footer with System Settings / Power buttons.
- Requires: `nmcli`, `bluetoothctl`, `wpctl`, `busctl`, `dbus-send`, `kreadconfig6`/`kwriteconfig6`,
  `powerprofilesctl`, `spectacle`, `python3` (each tile hides itself when its tool is missing).

## Install

```sh
sh install.sh
```

Or from a release file: `kpackagetool6 -t Plasma/Applet -i releases/io.github.chethan62.Win11Tray.plasmoid`

Then right-click the panel > Add Widgets > **Win11 Quick Settings**. It replaces the
System Tray widget; keep the Notifications widget for the bell + popups.

## Customise

![Configure page](docs/configure.png)

Right-click the widget > **Configure Win11 Quick Settings**: panel/tile icon sizes,
tile style, tile height, columns, spacing, corner radius, popup width, which slider/tray/footer
sections show, and the dark/light color scheme names used by the Dark mode tile.

## Build / uninstall

```sh
sh build.sh                                                   # releases/*.plasmoid
kpackagetool6 -t Plasma/Applet -r io.github.chethan62.Win11Tray
```

License: MIT
