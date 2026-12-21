# Win11 Quick Settings

![Quick Settings flyout](docs/quick-settings.png)

Windows 11-style system tray + quick-settings flyout for KDE Plasma 6.

- **Panel**: wifi / volume / battery icons + overflow chevron (click = flyout, wheel = volume).
- **Flyout**: 3x3 tiles (Wi-Fi, Bluetooth, Airplane mode, Night light, Dark mode,
  Power saver, Do not disturb, Microphone, Screenshot), brightness + volume sliders,
  app tray icons (left click = activate, right click = dbusmenu context menu),
  battery footer with System Settings / Power buttons; hover tooltips on tiles,
  sliders (live %) and tray icons. Dragging the volume slider while muted
  un-mutes (Windows 11 behaviour). The applet's own tray tooltip refreshes its
  state on hover, so volume/battery/network text is current even between polls.
- Requires: `nmcli`, `bluetoothctl`, `wpctl`, `busctl`, `dbus-send`, `kreadconfig6`/`kwriteconfig6`,
  `powerprofilesctl`, `spectacle`, `python3` (each tile hides itself when its tool is missing).

## Install

From a fresh clone:

```sh
git clone https://github.com/chethan62/win11-quick-settings.git
cd win11-quick-settings
sh install.sh           # installs the widget, or upgrades if already installed
```

Or drive `kpackagetool6` directly:

```sh
sh install.sh                                                                      # install or upgrade from this checkout
kpackagetool6 -t Plasma/Applet -i releases/io.github.chethan62.Win11Tray.plasmoid  # install from a package
kpackagetool6 -t Plasma/Applet -u releases/io.github.chethan62.Win11Tray.plasmoid  # upgrade installed
kpackagetool6 -t Plasma/Applet -r io.github.chethan62.Win11Tray                    # uninstall
sh build.sh                                                                        # rebuild releases/*.plasmoid
```


Then right-click the panel > Add Widgets > **Win11 Quick Settings**. It replaces the
System Tray widget; keep the Notifications widget for the bell + popups. If the
panel does not pick up an install/upgrade: `systemctl --user restart plasma-plasmashell`.

### Uninstall

Remove the widget from the panel first (right-click it > **Remove**), then:

```sh
kpackagetool6 -t Plasma/Applet -r io.github.chethan62.Win11Tray
systemctl --user restart plasma-plasmashell   # only if a stale entry remains in the panel
```

The source checkout and `releases/*.plasmoid` stay untouched; reinstall anytime with
`sh install.sh` or `kpackagetool6 -t Plasma/Applet -i releases/io.github.chethan62.Win11Tray.plasmoid`.

## Customise

![Configure page](docs/configure.png)

Right-click the widget > **Configure Win11 Quick Settings**: panel/tile icon sizes,
tile style, tile height, columns, spacing, corner radius, popup width, which slider/tray/footer
sections show, and the dark/light color scheme names used by the Dark mode tile.

License: MIT (see LICENSE).

## Translations

All user-visible strings use `i18n()`/`i18np()`. Regenerate the template with
`sh scripts/extract-i18n.sh` (`po/template.pot`).
