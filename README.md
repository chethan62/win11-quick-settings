# Win11 Quick Settings

![Quick Settings flyout](docs/quick-settings.png)

Windows 11-style system tray + quick-settings flyout for KDE Plasma 6.

- **Panel**: wifi / volume / battery icons + overflow chevron (click = flyout, wheel
  over the volume icon = adjust volume, 1 step = 5%). The volume icon uses the
  speaker glyph (muted shows the muted speaker; headphones devices show headphones).
- **Flyout**: 3x3 tiles (Wi-Fi, Bluetooth, Airplane mode, Night light, Dark mode,
  Power saver, Do not disturb, Microphone, Screenshot), brightness, volume and
  microphone-gain sliders (click a slider icon to mute), power-mode picker on the
  **Power saver** tile (performance / balanced / power-saver), screenshot-mode
  picker on the **Screenshot** tile (region / active window / current screen / full screen),
  app tray icons (left click = activate, right click = dbusmenu context menu),
  battery footer with System Settings / Power buttons; hover tooltips on tiles,
  sliders (live %) and tray icons. Dragging the volume slider while muted
  un-mutes (Windows 11 behaviour). **Audio devices / mixer**: output and input
  device buttons under the sliders open the KDE-style mixer — switch the default
  output or microphone (streams on the old default follow it), plus per-application
  rows with mute, volume slider and an output-device menu (applications) or
  input-device menu (recording apps), with device and app icons and tooltips
  naming the current device (full device names in tooltips when labels truncate);
  **Move all** routes every playing app to the default output.
  **Icon themes**: Windows 11 (bundled Fluent glyphs), KDE Breeze (system theme
  icons) or Lucide (bundled outline glyphs), switchable under Configure →
  Icon theme. Bundled SVGs are tinted to the active foreground color and live in
  `contents/icons/` (Fluent UI System Icons, MIT; Lucide, ISC — licenses included).
  Clicking the **Wi-Fi tile** expands a network
  picker (connected network pinned first, signal icons, lock marks); open networks
  connect directly and secured ones show an inline password prompt (the password is
  passed to `nmcli`, so KDE Wallet never prompts); clicking the connected network
  disconnects it, and saved profiles not in range are listed as **Saved** (click
  connects via the stored profile, no wallet prompt); the × button on known networks
  asks before forgetting the saved profile. Clicking the **Bluetooth tile**
  expands a device picker (connected/paired first, status labels); **Scan** rescans
  and a click connects (pairing first if needed) or disconnects a connected device.
  A bundled BlueZ pairing agent (`contents/code/bt-agent.py`, registered as default
  agent on scan/connect) auto-confirms numeric-comparison prompts and answers
  legacy PIN requests with `0000`, so pairing succeeds without a console prompt.
  App tray icons are ordered
  alphabetically by title, and SNI `IconPixmap` payloads are decoded to cached PNGs
  (`~/.cache/win11-quick-settings`) when an app has no themed `IconName`. The applet's own tray tooltip
  refreshes its state on hover, so volume/battery/network text is current even
  between polls. Tray icons get a mid-tone plate on light themes so white SNI
  glyphs stay visible.
- Requires: `nmcli`, `bluetoothctl`, `wpctl`, `pactl`, `busctl`, `dbus-send`, `kreadconfig6`/`kwriteconfig6`,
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

Right-click the widget > **Configure Win11 Quick Settings**: icon theme (Windows 11 Fluent / KDE Breeze / Lucide), panel/tile icon sizes, tile style, tile height, columns, spacing, corner radius, popup width, which slider/tray/footer/audio
sections show (audio devices + mixer toggle, microphone input button toggle), and the
dark/light color scheme names used by the Dark mode tile.

License: MIT (see LICENSE).

## Keyboard & accessibility

- Delegates expose `Accessible` roles/names/descriptions; tab-focusable views and buttons
  carry visible focus rings.
- Start Menu: search + `↑/↓/Enter/Esc`; `Tab` to the category list, app list/grid, pinned
  list/grid or Places list; `Enter` launches, `Menu` key opens the jump/unpin menu, `Esc`
  goes back/closes.
- Win11 Quick Settings: `Tab` through tiles → pickers (Wi-Fi/Bluetooth rows, audio device
  rows and inline device choosers) → sliders and their mute buttons → app tray icons →
  footer; `Space`/`Enter` activates the focused row/button, slider arrow keys adjust
  value, `Esc` closes. Audio mixer rows expose button roles, names and visible focus rings.
- Magic Dock: `Left`/`Right` move the dock selection, `Enter`/`Space` launch/activate/minimize,
  `Menu` key opens the window menu.

## Code layout

- `contents/ui/`: `main.qml` (layout, tiles, tray, footer, wiring) plus
  `WifiPanel.qml`, `BtPanel.qml`, `PowerPanel.qml`, `ShotPanel.qml`,
  `AudioPanel.qml`, `TileGrid.qml`, `TrayRow.qml`, `FooterBar.qml`, `IconButton.qml`,
  `SliderRow.qml`, `GlyphIcon.qml`, `configAppearance.qml`.
- `contents/code/`: `qs.sh` (dispatcher over `lib/audio.sh`, `lib/bt.sh`,
  `lib/power.sh`, `lib/system.sh`, `lib/wifi.sh`), `bt-agent.py`, `tray.py`.

## Testing and CI

```sh
sh scripts/test.sh     # start-menu: PlasmoidItem contract check, qmllint, qmltestrunner, package
sh scripts/check.sh    # quick-settings: qs.sh parser fixture tests, qmllint, build, package check
```

`.github/workflows/ci.yml` runs the same checks on push/PR. Manual Plasma smoke tests still
matter (synthetic input cannot fully replace a real session).

## DPI / scaling

Sizes are scaled by `Kirigami.Units.gridUnit / 18` so larger font DPI scales tiles,
icons, tray buttons and the compact cluster together; the popup width/height are
clamped to `Screen` and the body becomes scrollable on small/high-scale screens
(e.g. 1080p at 200%). Configuration values stay at their default-DPI meanings.

## Headphone route (laptops with broken HDA jack-detect)

If the analog sink's headphone port reports `unavailable` and WirePlumber keeps
choosing HDMI, run `sh scripts/headphone-route.sh` and install the user service:

```sh
cp docs/win11-headphone.service.example ~/.config/systemd/user/win11-headphone.service
systemctl --user daemon-reload && systemctl --user enable --now win11-headphone.service
```

This sets the HDMI card profile off, picks `analog-output-headphones` when jack
detect reports the port available (falling back to speakers when the jack is
unplugged/undetected) and makes the analog sink the default, so Pulse/PipeWire clients
still have a valid default node. The widget also falls back to `pactl` for volume
state when WirePlumber has no default node metadata.

## Requirements and troubleshooting

- Plasma 6 / Kirigami (tested on Plasma 6.6, CachyOS).
- After installing/upgrading: `systemctl --user restart plasma-plasmashell`.
- QML warnings: `QT_LOGGING_RULES="qml.debug=true" journalctl --user -f -u plasma-plasmashell`.
- Kicker crash guard: models must receive the `PlasmoidItem` root (`appletInterface: root`).

## Translations

All user-visible strings use `i18n()`/`i18np()`. Regenerate the template with
`sh scripts/extract-i18n.sh` (`po/template.pot`).
