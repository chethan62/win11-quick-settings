import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls as QQC
import QtQuick.Templates as T
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.components as PC3
import org.kde.notificationmanager as NotificationManager

PlasmoidItem {
    id: root

    readonly property var cfg: Plasmoid.configuration
    // Font/DPI-relative scale: stays 1 at default gridUnit 18, grows with font
    // DPI/size (Qt handles display scale factor itself for logical pixels).
    readonly property real dpiScale: Math.max(0.75, Math.min(3, Kirigami.Units.gridUnit / 18.0))
    readonly property int tileHeightPx: Math.round(cfg.tileHeight * dpiScale)
    readonly property int tileIconPx: Math.round(cfg.tileIconSize * dpiScale)
    readonly property int cornerPx: Math.round(cfg.cornerRadius * dpiScale)
    readonly property string scriptPath: decodeURIComponent(
        Qt.resolvedUrl("../code/qs.sh").toString().replace(/^file:\/\//, ""))
    readonly property string trayPath: decodeURIComponent(
        Qt.resolvedUrl("../code/tray.py").toString().replace(/^file:\/\//, ""))

    // ------------------------------------------------------------------ state
    property var st: ({})            // key=value from `qs.sh state`
    property var holds: ({})         // key -> { v, t } optimistic values
    property bool refreshing: false
    property var trayItems: []
    property bool trayBusy: false
    property int dndTick: 0
    property var menu: null          // open tray context menu: { svc, path, title, items, stack }
    property var wifiNets: []
    property bool wifiOpen: false
    property bool wifiBusy: false
    property string wifiPendingSsid: ""
    property string wifiPass: ""
    property string wifiError: ""
    property string wifiForgetSsid: ""
    property bool wifiSavedTry: false
    property var btDevices: []       // bluetoothctl devices: { addr, name, conn, paired }
    property bool btOpen: false
    property bool btBusy: false
    property bool btScanning: false
    property string btError: ""
    property var profiles: []        // powerprofilesctl: [{ name, active }]
    property bool powerOpen: false
    property bool powerBusy: false
    property bool shotOpen: false
    property var sinks: []           // pulse sinks: { idx, name, desc, def }
    property var streams: []         // sink-inputs: { idx, sink, app, vol, mute, icon }
    property var sources: []         // pulse sources: { idx, name, desc, def }
    property var recStreams: []      // source-outputs: { idx, sink, app, vol, mute, icon }
    property bool audioOpen: false
    property bool audioBusy: false
    readonly property string currentSinkDesc: {
        const s = sinks.find(x => x.def);
        return s ? s.desc : "";
    }
    readonly property string currentSourceDesc: {
        const s = sources.find(x => x.def);
        return s ? s.desc : "";
    }
    readonly property string currentSinkIcon: {
        const s = sinks.find(x => x.def);
        return (s && s.icon) ? s.icon : "audio-card";
    }
    readonly property string currentSourceIcon: {
        const s = sources.find(x => x.def);
        return (s && s.icon) ? s.icon : "audio-input-microphone";
    }

    // ------------------------------------------------------------------- look
    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property color onAccent: (0.299 * accent.r + 0.587 * accent.g + 0.114 * accent.b) > 0.62 ? "#1a1a1a" : "#ffffff"
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    readonly property color tileBg: alpha(Kirigami.Theme.textColor, 0.09)
    readonly property color tileBgHover: alpha(Kirigami.Theme.textColor, 0.14)
    readonly property color tileBgPress: alpha(Kirigami.Theme.textColor, 0.05)
    readonly property color tileBorder: alpha(Kirigami.Theme.textColor, 0.08)
    readonly property color activeBg: accent
    readonly property color activeBgHover: Qt.lighter(accent, 1.12)
    readonly property color activeFg: onAccent
    readonly property color sliderBg: alpha(Kirigami.Theme.textColor, 0.18)

    // ----------------------------------------------------------- derived state
    readonly property string netType: {
        const s = st.net || ""; const i = s.indexOf(":");
        return i < 0 ? "" : s.slice(0, i);
    }
    readonly property string netName: {
        const s = st.net || ""; const i = s.indexOf(":");
        return i < 0 ? "" : s.slice(i + 1).replace(/\\:/g, ":");
    }
    // Logical glyph keys resolved by GlyphIcon per iconTheme (Fluent/Breeze/Lucide).
    readonly property string netIcon: st.airplane === "1" ? "airplane"
        : netType === "802-11-wireless" ? "wifi-100"
        : netType === "802-3-ethernet" ? "ethernet"
        : netType !== "" ? "ethernet" : "wifi-off"
    readonly property bool hasBattery: st.bat !== undefined && st.bat !== ""
    readonly property string batteryIcon: {
        if (!hasBattery) return "battery-full";
        if (st.charging === "1") return "battery-charging";
        const p = Number(st.bat || 0);
        return p <= 20 ? "battery-low" : p <= 50 ? "battery-mid"
            : p <= 80 ? "battery-high" : "battery-full";
    }
    readonly property bool hasVolume: st.vol !== undefined
    readonly property real volume: Number(st.vol || 0)
    readonly property bool muted: st.mute === "1"
    readonly property string volumeIcon: {
        if (muted || volume <= 0) return "volume-muted";
        const s = sinks.find(x => x.def);
        return (s && s.icon === "audio-headphones") ? "headphones" : "volume";
    }
    readonly property bool hasMic: st.micvol !== undefined && st.micmute !== undefined
    readonly property real micVolume: Number(st.micvol || 0)
    readonly property bool micMuted: st.micmute === "1"
    readonly property string micIcon: (micMuted || micVolume <= 0) ? "mic-off" : "mic"
    function deviceGlyph(breeze) {
        if (breeze === "audio-headphones") return "headphones";
        if (breeze === "video-display") return "tv";
        if (breeze === "audio-card") return "audio-card";
        if (breeze === "audio-input-microphone") return "mic";
        return "speaker";
    }

    // ------------------------------------------------------- do not disturb
    NotificationManager.Settings {
        id: notifSettings
        Component.onCompleted: if ("live" in notifSettings) notifSettings.live = true
    }
    Timer { interval: 4000; repeat: true; running: true; onTriggered: root.dndTick++ }
    readonly property bool dndOn: {
        dndTick;
        const d = notifSettings.notificationsInhibitedUntil;
        const timed = !!d && !isNaN(d) && d > new Date();
        return timed || !!notifSettings.notificationsInhibitedByApplication;
    }
    function toggleDnd() {
        if (dndOn) {
            notifSettings.notificationsInhibitedUntil = undefined;
            try { notifSettings.revokeApplicationInhibitions(); } catch (e) {}
        } else {
            const d = new Date();
            d.setFullYear(d.getFullYear() + 1);
            notifSettings.notificationsInhibitedUntil = d;
        }
        notifSettings.save();
        dndTick++;
    }

    // ------------------------------------------------------------------- exec
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        property var cbs: ({})
        property int n: 0
        onNewData: (sourceName, data) => {
            const cb = cbs[sourceName];
            delete cbs[sourceName];
            disconnectSource(sourceName);
            if (cb) cb(data["stdout"] || "", data["exit code"]);
        }
        function run(cmd, cb) {
            n += 1;
            const src = cmd + " #w11qs" + n;   // unique source so commands never collapse
            if (cb) cbs[src] = cb;
            connectSource(src);
        }
    }
    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }
    function run(cmd, cb) { exec.run(cmd, cb); }
    function sh(args, cb) { exec.run("sh " + q(scriptPath) + " " + args, cb); }
    function hold(k, v) {
        const o = Object.assign({}, holds); o[k] = { v: v, t: Date.now() + 4000 }; holds = o;
    }

    function refresh() {
        if (refreshing) return;
        refreshing = true;
        sh("state", out => {
            refreshing = false;
            const o = {};
            out.split("\n").forEach(l => {
                const i = l.indexOf("=");
                if (i > 0) o[l.slice(0, i)] = l.slice(i + 1).trim();
            });
            const now = Date.now();
            for (const k in holds) if (holds[k].t > now && st[k] !== undefined) o[k] = holds[k].v;
            st = o;
        });
    }

    function refreshTray() {
        if (trayBusy) return;
        trayBusy = true;
        run("python3 " + q(trayPath) + " list", out => {
            trayBusy = false;
            try {
                const a = JSON.parse(out || "[]");
                if (Array.isArray(a)) trayItems = a;
            } catch (e) {}
        });
    }

    function refreshWifi() {
        if (root.st.wifi !== "1") { root.wifiNets = []; root.wifiBusy = false; return; }
        root.wifiBusy = true;
        sh("wifilist", out => {
            const a = [];
            String(out || "").split("\n").forEach(line => {
                if (!line) return;
                const f = line.split("\t");
                if (f.length < 4) return;
                a.push({ inuse: f[0] === "1", signal: Number(f[1] || 0),
                         secured: f[2] !== "", saved: false, ssid: f.slice(3).join("\t") });
            });
            // Saved profiles: mark known networks and list ones out of range
            // (connect uses the stored profile; non-interactive, no KDE Wallet prompt).
            const seen = new Set(a.map(x => x.ssid));
            sh("wifisaved", sout => {
                root.wifiBusy = false;
                const names = new Set();
                String(sout || "").split("\n").forEach(line => {
                    const ssid = line.trim().replace(/\\:/g, ":");
                    if (ssid) names.add(ssid);
                });
                a.forEach(x => { x.known = names.has(x.ssid) || x.inuse; });
                names.forEach(ssid => {
                    if (!seen.has(ssid))
                        a.push({ inuse: false, signal: 0, secured: true, saved: true, known: true, ssid: ssid });
                });
                a.sort((x, y) => (Number(y.inuse) - Number(x.inuse))
                    || (Number(x.saved) - Number(y.saved)) || (y.signal - x.signal));
                root.wifiNets = a;
            });
        });
    }

    function connectWifi(net) {
        if (!net || !net.ssid) return;
        root.wifiError = "";
        root.wifiPass = "";
        if (net.inuse) {
            root.sh("wifidisconnect " + q(net.ssid), (out, code) => {
                if (code !== 0) root.wifiError = i18n("Could not disconnect from %1", net.ssid);
                root.refresh();
                root.refreshWifi();
            });
            return;
        }
        if (net.saved) {
            root.sh("wifisavedconnect " + q(net.ssid), (out, code) => {
                if (code !== 0) root.wifiError = i18n("Could not connect to %1", net.ssid);
                root.refresh();
                root.refreshWifi();
            });
            return;
        }
        // Secured networks always go through our password prompt: letting nmcli
        // reuse a saved profile triggers a KDE Wallet unlock dialog instead.
        if (net.secured && !net.inuse) {
            root.wifiPendingSsid = net.ssid;
        } else {
            root.sh("wificonnect " + q(net.ssid), (out, code) => {
                if (code !== 0) root.wifiError = i18n("Could not connect to %1", net.ssid);
                root.refresh();
                root.refreshWifi();
            });
        }
    }

    function forgetWifi() {
        const ssid = root.wifiForgetSsid;
        if (!ssid) return;
        root.sh("wififorget " + q(ssid), (out, code) => {
            if (code !== 0) root.wifiError = i18n("Could not forget %1", ssid);
            root.wifiForgetSsid = "";
            root.refresh();
            root.refreshWifi();
        });
    }

    function submitWifiPassword() {
        if (!root.wifiPendingSsid || root.wifiPass.length === 0) return;
        root.wifiError = "";
        const ssid = root.wifiPendingSsid;
        root.sh("wificonnect " + q(ssid) + " " + q(root.wifiPass), (out, code) => {
            if (code === 0) {
                root.wifiPendingSsid = "";
                root.wifiPass = "";
                root.refresh();
                root.refreshWifi();
            } else {
                root.wifiError = i18n("Wrong password or connection failed");
            }
        });
    }

    function refreshBt() {
        if (root.btBusy) return;
        root.btBusy = true;
        root.sh("btlist", out => {
            root.btBusy = false;
            const a = [];
            String(out || "").split("\n").forEach(line => {
                if (!line) return;
                const f = line.split("\t");
                if (f.length < 4 || !f[0]) return;
                a.push({ addr: f[0], name: f[1] || f[0], conn: f[2] === "1", paired: f[3] === "1" });
            });
            const s = JSON.stringify(a);
            if (s !== JSON.stringify(root.btDevices)) root.btDevices = a;
        });
    }
    function startBtScan() {
        if (root.btScanning) return;
        root.btError = "";
        root.btScanning = true;
        root.refreshBt();
        root.sh("btscan", () => {
            root.btScanning = false;
            root.refreshBt();
        });
    }
    function takeShot(mode) {
        root.shotOpen = false;
        root.expanded = false;
        root.sh("shot " + q(mode));
    }
    function refreshProfiles() {
        if (root.powerBusy) return;
        root.powerBusy = true;
        root.sh("profiles", out => {
            root.powerBusy = false;
            const a = [];
            String(out || "").split("\n").forEach(line => {
                const f = line.split("\t");
                if (f.length < 2 || !f[0]) return;
                a.push({ name: f[0], active: f[1] === "1" });
            });
            if (JSON.stringify(a) !== JSON.stringify(root.profiles)) root.profiles = a;
        });
    }
    function profileLabel(n) {
        return String(n || "").split("-").map(s => s.charAt(0).toUpperCase() + s.slice(1)).join(" ");
    }
    function profileGlyph(n) {
        return n === "power-saver" ? "battery-saver" : n === "performance" ? "battery-charging" : "battery-mid";
    }
    function setProfile(name) {
        if (!name) return;
        root.sh("profile " + q(name), () => {
            root.refresh();
            root.refreshProfiles();
            root.powerOpen = false;
        });
    }

    function connectBt(d) {
        if (!d || !d.addr) return;
        root.btError = "";
        if (d.conn) {
            root.sh("btdisconnect " + q(d.addr), () => { root.refresh(); root.refreshBt(); });
            return;
        }
        root.sh("btconnect " + q(d.addr), (out, code) => {
            if (code !== 0) root.btError = i18n("Could not connect to %1", d.name);
            root.refresh();
            root.refreshBt();
        });
    }

    function refreshAudio() {
        if (root.audioBusy) return;
        root.audioBusy = true;
        root.sh("audiolist", out => {
            root.audioBusy = false;
            const sk = [], st = [], so = [], rc = [];
            String(out || "").split("\n").forEach(l => {
                const f = l.split("\t");
                if (f[0] === "sink" && f.length >= 5)
                    sk.push({ idx: f[1], name: f[2], desc: f[3], def: f[4] === "1", icon: f[5] || "" });
                else if (f[0] === "source" && f.length >= 5)
                    so.push({ idx: f[1], name: f[2], desc: f[3], def: f[4] === "1", icon: f[5] || "" });
                else if ((f[0] === "stream" || f[0] === "recstream") && f.length >= 6)
                    (f[0] === "stream" ? st : rc).push({ idx: f[1], sink: f[2], app: f[3],
                        vol: Number(f[4] || 0) / 100, mute: f[5] === "1", icon: f[6] || "" });
            });
            // Skip identical updates so open menus/slider drags aren't torn down by the poll.
            const same = JSON.stringify([sk, st, so, rc])
                === JSON.stringify([root.sinks, root.streams, root.sources, root.recStreams]);
            if (same) return;
            root.sinks = sk;
            root.streams = st;
            root.sources = so;
            root.recStreams = rc;
        });
    }
    function setSink(name) {
        if (!name) return;
        root.sh("setsink " + q(name), () => {
            root.audioOpen = false;
            root.refresh();
            root.refreshAudio();
        });
    }
    function moveStream(idx, name) {
        root.sh("movesink " + q(idx) + " " + q(name), root.refreshAudio);
    }
    function moveAllApps() {
        const s = root.sinks.find(x => x.def) || root.sinks[0];
        if (!s) return;
        root.sh("moveall " + q(s.idx), root.refreshAudio);
    }
    function setStreamVol(idx, v) {
        root.sh("streamvol " + q(idx) + " " + Math.round(Math.max(0, Math.min(1, v)) * 100),
                root.refreshAudio);
    }
    function toggleStreamMute(idx) {
        root.sh("streammute " + q(idx), root.refreshAudio);
    }
    function setSource(name) {
        if (!name) return;
        root.sh("setsource " + q(name), () => {
            root.audioOpen = false;
            root.refresh();
            root.refreshAudio();
        });
    }
    function moveRecStream(idx, name) {
        root.sh("movesourceoutput " + q(idx) + " " + q(name), root.refreshAudio);
    }
    function setRecVol(idx, v) {
        root.sh("recvol " + q(idx) + " " + Math.round(Math.max(0, Math.min(1, v)) * 100),
                root.refreshAudio);
    }
    function toggleRecMute(idx) {
        root.sh("recmute " + q(idx), root.refreshAudio);
    }

    Timer { interval: 2500; repeat: true; running: root.expanded; triggeredOnStart: true; onTriggered: { root.refresh(); root.refreshAudio(); if (root.btOpen) root.refreshBt() } }
    Timer { interval: 20000; repeat: true; running: !root.expanded; triggeredOnStart: true; onTriggered: root.refresh() }
    Timer { interval: 5000; repeat: true; running: root.expanded; triggeredOnStart: true; onTriggered: root.refreshTray() }
    Component.onCompleted: refreshTray()
    onExpandedChanged: function() {
        if (root.expanded) { refresh(); refreshTray(); refreshAudio(); }
        else { menu = null; root.wifiOpen = false; root.wifiPendingSsid = ""; root.wifiError = "";
            root.wifiForgetSsid = "";
            root.btOpen = false; root.btError = ""; root.btScanning = false;
            root.powerOpen = false; root.audioOpen = false; root.shotOpen = false; }
    }

    // ------------------------------------------------------------------ tiles
    readonly property var tiles: [
        { key: "wifi", label: i18n("Wi-Fi"), icon: root.netIcon, active: st.wifi === "1",
          available: st.wifihw === "1", sub: st.wifi === "1" ? (root.netName || i18n("On")) : i18n("Off") },
        { key: "bluetooth", label: i18n("Bluetooth"), icon: "bluetooth", active: st.bt === "1",
          available: st.bthw === "1", sub: st.bt === "1" ? i18n("On") : i18n("Off") },
        { key: "airplane", label: i18n("Airplane mode"), icon: "airplane", active: st.airplane === "1",
          available: st.airplanehw === "1" },
        { key: "night", label: i18n("Night light"), icon: "night-light",
          active: st.night === "1", available: true },
        { key: "dark", label: i18n("Dark mode"), icon: st.dark === "1" ? "moon" : "sun", active: st.dark === "1", available: true },
        { key: "saver", label: i18n("Power saver"), icon: "battery-saver", active: st.saver === "1",
          available: st.saverhw === "1" },
        { key: "dnd", label: i18n("Do not disturb"), icon: dndOn ? "bell-off" : "bell",
          active: dndOn, available: true },
        { key: "mic", label: i18n("Microphone"), icon: st.micmute === "1" ? "mic-off" : "mic", active: st.micmute === "1",
          available: st.micmute !== undefined },
        { key: "shot", label: i18n("Screenshot"), icon: "screenshot", active: false, available: true }
    ].filter(t => t.available)

    function act(key) {
        switch (key) {
        case "wifi": {
            const on = st.wifi === "1";
            if (on) {
                root.wifiOpen = !root.wifiOpen;
                if (root.wifiOpen) { root.btOpen = false; root.powerOpen = false; root.shotOpen = false; root.refreshWifi(); }
            } else {
                hold("wifi", "1");
                sh("wifi on", () => {
                    root.refresh();
                    root.wifiOpen = true;
                    root.btOpen = false;
                    root.refreshWifi();
                });
            }
            break;
        }
        case "bluetooth": {
            const on = st.bt === "1";
            if (on) {
                root.btOpen = !root.btOpen;
                if (root.btOpen) { root.wifiOpen = false; root.powerOpen = false; root.shotOpen = false; root.startBtScan(); }
                else root.btError = "";
            } else {
                hold("bt", "1");
                sh("bt on", () => {
                    root.refresh();
                    root.wifiOpen = false;
                    root.btOpen = true;
                    root.startBtScan();
                });
            }
            break;
        }
        case "airplane": {
            const on = st.airplane === "1";
            hold("airplane", on ? "0" : "1");
            sh("airplane " + (on ? "off" : "on"), refresh);
            break;
        }
        case "night": {
            const on = st.night === "1";
            hold("night", on ? "0" : "1");
            sh("night " + (on ? "off" : "on"), refresh);
            break;
        }
        case "dark": {
            const on = st.dark === "1";
            hold("dark", on ? "0" : "1");
            sh("scheme " + q(on ? cfg.lightScheme : cfg.darkScheme), refresh);
            break;
        }
        case "saver": {
            root.powerOpen = !root.powerOpen;
            if (root.powerOpen) {
                root.wifiOpen = false;
                root.btOpen = false;
                root.shotOpen = false;
                root.refreshProfiles();
            }
            break;
        }
        case "dnd": toggleDnd(); break;
        case "mic": {
            const on = st.micmute === "1";
            hold("micmute", on ? "0" : "1");
            sh("micmute", refresh);
            break;
        }
        case "shot":
            root.shotOpen = !root.shotOpen;
            if (root.shotOpen) {
                root.wifiOpen = false; root.btOpen = false; root.powerOpen = false;
            }
            break;
        }
    }

    function wheelVolume(w) {
        if (!w) return;
        w.accepted = true;
        if (!root.hasVolume) { root.refresh(); return; }
        const d = w.angleDelta.y !== 0 ? w.angleDelta.y : -w.angleDelta.x;
        if (d !== 0) {
            // Use the optimistic value when recent wheel steps are still queued,
            // otherwise fast scrolling reads a stale st.vol and drops steps.
            const h = root.holds.vol;
            const base = (h && h.t > Date.now()) ? Number(h.v) : root.volume;
            root.setVolume(base + d / 120 * 0.05);
        }
    }
    function setVolume(v) {
        if (!isFinite(v)) return;
        v = Math.max(0, Math.min(1, v));
        hold("vol", v.toFixed(2));
        sh("vol " + Math.round(v * 100), () => root.refresh());
    }
    function setBrightness(v) {
        v = Math.max(0.01, Math.min(1, v));
        hold("bright", String(Math.round(v * 100)));
        sh("brightness " + Math.round(v * 100));
    }
    function toggleMute() { sh("mute", refresh); }
    function toggleMicMute() { sh("micmute", refresh); }
    function setMicVolume(v) {
        if (!isFinite(v)) return;
        v = Math.max(0, Math.min(1, v));
        hold("micvol", v.toFixed(2));
        sh("micvol " + Math.round(v * 100), () => root.refresh());
    }

    function activateTray(it, button, x, y) {
        if (button === Qt.RightButton) { openMenu(it); return; }
        run("python3 " + q(trayPath) + " activate " + q(it.svc) + " " + q(it.path) + " " + (x || 0) + " " + (y || 0));
        expanded = false;
    }

    function openMenu(it) {
        // Apps without a dbusmenu still get a chance to show their own menu.
        if (!it.menu) { run("python3 " + q(trayPath) + " context " + q(it.svc) + " " + q(it.path) + " 0 0"); return; }
        run("python3 " + q(trayPath) + " menu " + q(it.svc) + " " + q(it.menu), out => {
            try {
                const items = JSON.parse(out || "[]");
                if (Array.isArray(items) && items.length > 0)
                    menu = { svc: it.svc, path: it.menu, title: it.title, items: items, stack: [] };
            } catch (e) {}
        });
    }
    function menuClick(info) {
        if (!menu) return;
        if (info.sub && info.children && info.children.length > 0) {
            menu = { svc: menu.svc, path: menu.path, title: info.label || menu.title,
                     items: info.children, stack: menu.stack.concat([{ title: menu.title, items: menu.items }]) };
            return;
        }
        run("python3 " + q(trayPath) + " event " + q(menu.svc) + " " + q(menu.path) + " " + info.id);
        menu = null;
    }
    function menuBack() {
        if (!menu || menu.stack.length === 0) return;
        const prev = menu.stack[menu.stack.length - 1];
        menu = { svc: menu.svc, path: menu.path, title: prev.title, items: prev.items,
                 stack: menu.stack.slice(0, -1) };
    }

    // --------------------------------------------------------------- tile view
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
            Keys.onSpacePressed: root.act(tile.info.key)
            Keys.onReturnPressed: root.act(tile.info.key)
            Keys.onEnterPressed: root.act(tile.info.key)
            readonly property bool pill: cfg.tileStyle === 1
            // Two-line Win11 label needs ~70 px of tile; shorter tiles keep the
            // old single-line label so nothing clips.
            readonly property bool twoLine: !pill && !!(info.sub && String(info.sub).length > 0) && root.tileHeightPx >= 70
            readonly property color fg: info.active ? root.activeFg : Kirigami.Theme.textColor
            Layout.fillWidth: true
            Layout.preferredWidth: 10
            Layout.preferredHeight: root.tileHeightPx
            clip: true
            radius: pill ? height / 2 : Math.min(root.cornerPx, height / 2)
            color: {
                if (info.active) {
                    return tma.pressed ? Qt.darker(root.accent, 1.1)
                        : tma.containsMouse ? root.activeBgHover : root.activeBg;
                }
                return tma.pressed ? root.tileBgPress
                    : tma.containsMouse ? root.tileBgHover : root.tileBg;
            }
            border.width: tile.activeFocus ? 2 : 1
            border.color: tile.activeFocus ? Kirigami.Theme.focusColor : (info.active
                ? root.alpha(root.activeFg, tma.containsMouse ? 0.34 : 0.16)
                : root.alpha(Kirigami.Theme.textColor, tma.containsMouse ? 0.18 : 0.12))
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
                    iconTheme: cfg.iconTheme
                    color: tile.fg
                    Layout.preferredWidth: root.tileIconPx
                    Layout.preferredHeight: root.tileIconPx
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
                onClicked: root.act(tile.info.key)
            }
            QQC.ToolTip.visible: tma.containsMouse && !tma.pressed
            QQC.ToolTip.delay: 700
            QQC.ToolTip.text: tile.info.sub ? tile.info.label + " · " + tile.info.sub : tile.info.label
        }
    }

    Component {
        id: sliderRowComp
        RowLayout {
            id: row
            property string icon: ""
            property string tip: ""
            property real value: 0
            property real minimum: 0
            signal userMoved(real v)
            signal iconClicked()
            spacing: Kirigami.Units.smallSpacing

            Item {
                id: muteBtn
                implicitWidth: Math.round(30 * root.dpiScale); implicitHeight: Math.round(30 * root.dpiScale)
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: row.tip
                Accessible.focusable: true
                Accessible.focused: muteBtn.activeFocus
                Keys.onSpacePressed: row.iconClicked()
                Keys.onReturnPressed: row.iconClicked()
                Keys.onEnterPressed: row.iconClicked()
                Rectangle {
                    anchors.fill: parent; radius: width / 2
                    color: Kirigami.Theme.textColor
                    opacity: sma.pressed ? 0.16 : sma.containsMouse ? 0.10 : 0
                    border.width: muteBtn.activeFocus ? 2 : 0
                    border.color: Kirigami.Theme.focusColor
                }
                GlyphIcon {
                    anchors.centerIn: parent; source: row.icon; iconTheme: cfg.iconTheme
                    width: Math.round(18 * root.dpiScale); height: Math.round(18 * root.dpiScale)
                }
                MouseArea {
                    id: sma; anchors.fill: parent; hoverEnabled: true
                    onClicked: { muteBtn.forceActiveFocus(); row.iconClicked(); }
                }
            }
            T.Slider {
                id: sl
                Layout.fillWidth: true
                Accessible.name: row.tip
                from: 0; to: 1
                live: true
                hoverEnabled: true
                wheelEnabled: true
                stepSize: 0.01
                padding: 6
                implicitWidth: 200
                implicitHeight: 26
                Binding on value { when: !sl.pressed; value: row.value }
                onMoved: row.userMoved(Math.max(row.minimum, sl.value))
                QQC.ToolTip.visible: sl.pressed || sl.hovered
                QQC.ToolTip.delay: 250
                QQC.ToolTip.text: Math.round(sl.value * 100) + "%"

                background: Item {
                    x: sl.leftPadding
                    y: sl.topPadding
                    width: sl.availableWidth
                    height: sl.availableHeight
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width; height: 4; radius: 2
                        color: root.sliderBg
                        Rectangle {
                            width: sl.handle.x - sl.leftPadding + sl.handle.width / 2
                            height: parent.height; radius: parent.radius
                            color: root.accent
                        }
                    }
                }
                handle: Rectangle {
                    readonly property bool hot: sl.pressed || sl.hovered
                    x: sl.leftPadding + sl.visualPosition * (sl.availableWidth - width)
                    y: sl.topPadding + sl.availableHeight / 2 - height / 2
                    implicitWidth: hot ? 20 : 16; implicitHeight: implicitWidth; radius: width / 2
                    color: root.accent
                    border.width: 2
                    border.color: root.alpha(root.activeFg, 0.55)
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
                    radius: Math.min(root.cornerPx, height / 2)
                    border.width: devRow.activeFocus ? 2 : 0
                    border.color: Kirigami.Theme.focusColor
                    color: devMouse.containsMouse ? root.tileBgHover
                        : (devRow.modelData.def ? root.tileBg : "transparent")
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                        anchors.rightMargin: Kirigami.Units.smallSpacing * 4
                        spacing: Kirigami.Units.smallSpacing
                        GlyphIcon {
                            source: root.deviceGlyph(devRow.modelData.icon || dl.fallbackIcon)
                            breezeName: devRow.modelData.icon || dl.fallbackIcon
                            iconTheme: cfg.iconTheme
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
                            iconTheme: cfg.iconTheme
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
                    iconTheme: cfg.iconTheme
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

    // ----------------------------------------------------------------- footer
    Component {
        id: iconBtnComp
        Item {
            id: ib
            property string icon: ""
            property string tip: ""
            signal clicked()
            implicitWidth: Math.round(30 * root.dpiScale); implicitHeight: Math.round(30 * root.dpiScale)
            Accessible.role: Accessible.Button
            Accessible.name: ib.tip
            Accessible.focusable: true
            Accessible.focused: ib.activeFocus
            activeFocusOnTab: true
            Keys.onSpacePressed: ib.clicked()
            Keys.onReturnPressed: ib.clicked()
            Rectangle {
                anchors.fill: parent; anchors.margins: 1; radius: 6
                color: Kirigami.Theme.textColor
                opacity: ibma.pressed ? 0.16 : ibma.containsMouse ? 0.10 : 0
                border.width: ib.activeFocus ? 2 : 0
                border.color: Kirigami.Theme.focusColor
            }
            GlyphIcon {
                anchors.centerIn: parent; source: ib.icon; iconTheme: cfg.iconTheme
                width: Math.round(18 * root.dpiScale); height: Math.round(18 * root.dpiScale)
                scale: ibma.pressed ? 0.92 : 1
            }
            MouseArea { id: ibma; anchors.fill: parent; hoverEnabled: true; onClicked: ib.clicked() }
            QQC.ToolTip.visible: ibma.containsMouse && ib.tip !== ""
            QQC.ToolTip.delay: 500
            QQC.ToolTip.text: ib.tip
        }
    }

    // --------------------------------------------------- compact representation
    compactRepresentation: MouseArea {
        id: compact
        hoverEnabled: true
        Accessible.role: Accessible.Button
        Accessible.name: i18n("Quick Settings")
        Accessible.focusable: true
        property bool wasExpanded: false

        // Fixed width: the panel sizes the applet once, so a width that grows
        // with the icons (volume/battery/arrow appear after the first refresh)
        // would center the overflow over the neighbouring applets.
        readonly property int slot: Math.max(12, Math.round((cfg.compactIconSize || 20) * root.dpiScale))
        readonly property int arrow: Math.round(slot * 0.75)
        readonly property int gap: Math.max(3, Math.round(4 * root.dpiScale))
        implicitWidth: slot * 3 + arrow + gap * 3 + Kirigami.Units.smallSpacing * 2
        implicitHeight: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing

        // Without Layout hints the panel sizes the applet by its default slot and
        // the centred row overflows over the neighbouring applets.
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
        Layout.maximumWidth: implicitWidth
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight

        onPressed: wasExpanded = root.expanded
        onClicked: root.expanded = !wasExpanded
        // Hovering the tray icon shows the Plasma tooltip; refresh state first
        // so its text is current even when the collapsed 20s poll is stale.
        onEntered: root.refresh()
        onWheel: w => root.wheelVolume(w)

        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: 5
            color: Kirigami.Theme.textColor
            opacity: root.expanded ? 0.14 : compact.containsMouse ? 0.08 : 0
        }

        RowLayout {
            id: grid
            anchors.centerIn: parent
            spacing: 4

            GlyphIcon { source: root.netIcon; iconTheme: cfg.iconTheme; Layout.preferredWidth: compact.slot; Layout.preferredHeight: compact.slot }
            GlyphIcon {
                source: root.volumeIcon
                iconTheme: cfg.iconTheme
                Layout.preferredWidth: compact.slot
                Layout.preferredHeight: compact.slot
                visible: root.hasVolume
            }
            GlyphIcon { source: root.batteryIcon; iconTheme: cfg.iconTheme; Layout.preferredWidth: compact.slot; Layout.preferredHeight: compact.slot; visible: root.hasBattery }
            GlyphIcon {
                source: "chevron-up"
                iconTheme: cfg.iconTheme
                Layout.preferredWidth: compact.arrow; Layout.preferredHeight: compact.arrow
                visible: root.trayItems.length > 0
                rotation: root.expanded ? 180 : 0
                opacity: 0.85
            }
        }
    }

    // ------------------------------------------------------ full representation
    fullRepresentation: Item {
        id: full
        readonly property int pad: Kirigami.Units.smallSpacing * 2
        focus: true
        Keys.onEscapePressed: Plasmoid.expanded = false

        readonly property int wantedW: Math.round(cfg.popupWidth * root.dpiScale)
        readonly property int popupW: Screen.width > 0
            ? Math.min(wantedW, Math.max(Kirigami.Units.gridUnit * 16, Screen.width - pad * 2))
            : wantedW
        readonly property int bodyH: content.implicitHeight
        readonly property int popupH: Screen.height > 0
            ? Math.min(bodyH + pad * 2, Math.max(Kirigami.Units.gridUnit * 18, Screen.height - Kirigami.Units.gridUnit))
            : bodyH + pad * 2
        Layout.minimumWidth: popupW
        Layout.preferredWidth: popupW
        Layout.maximumWidth: popupW
        Layout.minimumHeight: popupH
        Layout.preferredHeight: popupH
        Layout.maximumHeight: popupH

        // Mica-style surface: soft top highlight fading into the dialog base.
        Rectangle {
            anchors.fill: parent
            radius: Kirigami.Units.cornerRadius
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.alpha(Kirigami.Theme.textColor, 0.055) }
                GradientStop { position: 0.45; color: "transparent" }
                GradientStop { position: 1.0; color: root.alpha(Kirigami.Theme.textColor, 0.018) }
            }
        }

        Flickable {
            id: scroll
            anchors.fill: parent
            anchors.margins: full.pad
            clip: true
            contentWidth: width
            contentHeight: content.implicitHeight
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: content
                width: scroll.width
                spacing: cfg.spacing

            // Toggle tiles
            GridLayout {
                Layout.fillWidth: true
                columns: Math.max(1, cfg.columns)
                columnSpacing: cfg.spacing
                rowSpacing: cfg.spacing
                Repeater {
                    model: root.tiles
                    delegate: tileComp
                }
            }

            // Wi-Fi network picker (expanded from the Wi-Fi tile)
            ColumnLayout {
                id: wifiPanel
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                visible: root.wifiOpen && root.st.wifi === "1"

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
                            root.wifiOpen = false;
                            root.wifiPendingSsid = "";
                            root.hold("wifi", "0");
                            root.sh("wifioff", root.refresh);
                        }
                    }
                    PC3.ToolButton {
                        text: i18n("Rescan")
                        Accessible.name: i18n("Rescan Wi-Fi networks")
                        onClicked: root.refreshWifi()
                    }
                    PC3.ToolButton {
                        icon.name: "window-close"
                        text: i18n("Close")
                        display: QQC.AbstractButton.IconOnly
                        Accessible.name: i18n("Close Wi-Fi networks")
                        onClicked: root.wifiOpen = false
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    visible: root.wifiPendingSsid !== ""
                    PC3.Label {
                        Layout.fillWidth: true
                        text: i18n("Connect to %1", root.wifiPendingSsid)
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
                            text: root.wifiPass
                            onTextEdited: root.wifiPass = text
                            onAccepted: root.submitWifiPassword()
                        }
                        PC3.Button {
                            text: i18n("Connect")
                            onClicked: root.submitWifiPassword()
                        }
                        PC3.Button {
                            text: i18n("Cancel")
                            onClicked: { root.wifiPendingSsid = ""; root.wifiPass = ""; root.wifiError = ""; }
                        }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    visible: root.wifiForgetSsid !== ""
                    PC3.Label {
                        Layout.fillWidth: true
                        text: i18n("Forget %1?", root.wifiForgetSsid)
                        elide: Text.ElideRight
                        font.weight: Font.Medium
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing
                        PC3.Button {
                            text: i18n("Forget")
                            Accessible.name: i18n("Forget %1", root.wifiForgetSsid)
                            onClicked: root.forgetWifi()
                        }
                        PC3.Button {
                            text: i18n("Cancel")
                            onClicked: root.wifiForgetSsid = ""
                        }
                    }
                }
                PC3.Label {
                    visible: root.wifiError !== ""
                    Layout.fillWidth: true
                    text: root.wifiError
                    color: Kirigami.Theme.negativeTextColor
                    elide: Text.ElideRight
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(contentHeight,
                        Kirigami.Units.gridUnit * 1.8 * 4 + 2 * 3)
                    visible: root.wifiNets.length > 0
                    clip: true
                    spacing: 2
                    model: root.wifiNets
                    QQC.ScrollBar.vertical: QQC.ScrollBar { policy: QQC.ScrollBar.AsNeeded }
                    delegate: Rectangle {
                        id: netRow
                        required property var modelData
                        width: ListView.view ? ListView.view.width : 0
                        height: Kirigami.Units.gridUnit * 1.8
                        radius: Math.min(root.cornerPx, height / 2)
                        color: netMouse.containsMouse ? root.tileBgHover
                            : (netRow.modelData.inuse ? root.tileBg : "transparent")
                        Accessible.role: Accessible.Button
                        Accessible.name: netRow.modelData.ssid
                            + (netRow.modelData.inuse ? " " + i18n("Connected") : netRow.modelData.saved ? " " + i18n("Saved") : "")
                        Accessible.focusable: true
                        MouseArea {
                            id: netMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.connectWifi(netRow.modelData)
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
                                Keys.onSpacePressed: root.wifiForgetSsid = netRow.modelData.ssid
                                Keys.onReturnPressed: root.wifiForgetSsid = netRow.modelData.ssid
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
                                    onClicked: root.wifiForgetSsid = netRow.modelData.ssid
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
                    visible: root.wifiNets.length === 0
                    text: root.wifiBusy ? i18n("Scanning…") : i18n("No Wi-Fi networks found")
                    opacity: 0.75
                }
            }


            // Bluetooth device picker (expanded from the Bluetooth tile)
            ColumnLayout {
                id: btPanel
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                visible: root.btOpen && root.st.bt === "1"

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
                            root.btOpen = false;
                            root.hold("bt", "0");
                            root.sh("bt off", root.refresh);
                        }
                    }
                    PC3.ToolButton {
                        text: root.btScanning ? i18n("Scanning…") : i18n("Scan")
                        Accessible.name: i18n("Scan for Bluetooth devices")
                        enabled: !root.btScanning
                        onClicked: root.startBtScan()
                    }
                    PC3.ToolButton {
                        icon.name: "window-close"
                        text: i18n("Close")
                        display: QQC.AbstractButton.IconOnly
                        Accessible.name: i18n("Close Bluetooth devices")
                        onClicked: root.btOpen = false
                    }
                }
                PC3.Label {
                    visible: root.btError !== ""
                    Layout.fillWidth: true
                    text: root.btError
                    color: Kirigami.Theme.negativeTextColor
                    elide: Text.ElideRight
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    visible: root.btDevices.length > 0
                    Repeater {
                        model: root.btDevices
                        delegate: Rectangle {
                        id: btRow
                        required property var modelData
                        activeFocusOnTab: true
                        Keys.onSpacePressed: root.connectBt(btRow.modelData)
                        Keys.onReturnPressed: root.connectBt(btRow.modelData)
                        Keys.onEnterPressed: root.connectBt(btRow.modelData)
                        Layout.fillWidth: true
                        height: Kirigami.Units.gridUnit * 1.8
                        radius: Math.min(root.cornerPx, height / 2)
                        border.width: btRow.activeFocus ? 2 : 0
                        border.color: Kirigami.Theme.focusColor
                        color: btMouse.containsMouse ? root.tileBgHover
                            : (btRow.modelData.conn ? root.tileBg : "transparent")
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
                            onClicked: { btRow.forceActiveFocus(); root.connectBt(btRow.modelData); }
                        }
                        }
                    }
                }
                PC3.Label {
                    visible: root.btDevices.length === 0
                    text: root.btScanning ? i18n("Scanning…") : i18n("No Bluetooth devices found")
                    opacity: 0.75
                }
            }

            // Power mode picker (expanded from the Power saver tile)
            ColumnLayout {
                id: powerPanel
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                visible: root.powerOpen && root.st.saverhw === "1" && root.profiles.length > 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    PC3.Label {
                        Layout.fillWidth: true
                        text: i18n("Power mode")
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    PC3.ToolButton {
                        text: i18n("Close")
                        icon.name: "window-close"
                        display: QQC.AbstractButton.IconOnly
                        Accessible.name: i18n("Close power modes")
                        onClicked: root.powerOpen = false
                    }
                }
                Repeater {
                    model: root.profiles
                    delegate: Rectangle {
                        id: profRow
                        required property var modelData
                        activeFocusOnTab: true
                        Keys.onSpacePressed: root.setProfile(profRow.modelData.name)
                        Keys.onReturnPressed: root.setProfile(profRow.modelData.name)
                        Layout.fillWidth: true
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 1.8
                        radius: Math.min(root.cornerPx, height / 2)
                        border.width: profRow.activeFocus ? 2 : 0
                        border.color: Kirigami.Theme.focusColor
                        color: profMouse.containsMouse ? root.tileBgHover
                            : (profRow.modelData.active ? root.tileBg : "transparent")
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                            anchors.rightMargin: Kirigami.Units.smallSpacing * 4
                            spacing: Kirigami.Units.smallSpacing
                            GlyphIcon {
                                source: root.profileGlyph(profRow.modelData.name)
                                iconTheme: cfg.iconTheme
                                Layout.preferredWidth: 18; Layout.preferredHeight: 18
                            }
                            PC3.Label {
                                Layout.fillWidth: true
                                text: root.profileLabel(profRow.modelData.name)
                                elide: Text.ElideRight
                                font.weight: profRow.modelData.active ? Font.Medium : Font.Normal
                            }
                            GlyphIcon {
                                visible: profRow.modelData.active
                                source: "check"
                                iconTheme: cfg.iconTheme
                                Layout.preferredWidth: 14; Layout.preferredHeight: 14
                            }
                        }
                        Accessible.role: Accessible.Button
                        Accessible.name: root.profileLabel(profRow.modelData.name)
                            + (profRow.modelData.active ? " " + i18n("Active") : "")
                        Accessible.focusable: true
                        Accessible.focused: profRow.activeFocus
                        MouseArea {
                            id: profMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { profRow.forceActiveFocus(); root.setProfile(profRow.modelData.name); }
                        }
                    }
                }
            }

            // Screenshot mode picker (expanded from the Screenshot tile)
            ColumnLayout {
                id: shotPanel
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                visible: root.shotOpen

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    PC3.Label {
                        Layout.fillWidth: true
                        text: i18n("Take screenshot")
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    PC3.ToolButton {
                        text: i18n("Close")
                        icon.name: "window-close"
                        display: QQC.AbstractButton.IconOnly
                        Accessible.name: i18n("Close screenshot options")
                        onClicked: root.shotOpen = false
                    }
                }
                Repeater {
                    model: [
                        { mode: "r", label: i18n("Rectangular region"), icon: "screenshot" },
                        { mode: "a", label: i18n("Active window"), icon: "screenshot" },
                        { mode: "m", label: i18n("Current screen"), icon: "video-display" },
                        { mode: "f", label: i18n("Full screen"), icon: "tv" }
                    ]
                    delegate: Rectangle {
                        id: shotRow
                        required property var modelData
                        activeFocusOnTab: true
                        Keys.onSpacePressed: root.takeShot(shotRow.modelData.mode)
                        Keys.onReturnPressed: root.takeShot(shotRow.modelData.mode)
                        Layout.fillWidth: true
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 1.8
                        radius: Math.min(root.cornerPx, height / 2)
                        border.width: shotRow.activeFocus ? 2 : 0
                        border.color: Kirigami.Theme.focusColor
                        color: shotMouse.containsMouse ? root.tileBgHover : "transparent"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Kirigami.Units.smallSpacing * 2
                            anchors.rightMargin: Kirigami.Units.smallSpacing * 4
                            spacing: Kirigami.Units.smallSpacing
                            GlyphIcon {
                                source: shotRow.modelData.icon
                                iconTheme: cfg.iconTheme
                                Layout.preferredWidth: 18; Layout.preferredHeight: 18
                            }
                            PC3.Label {
                                Layout.fillWidth: true
                                text: shotRow.modelData.label
                                elide: Text.ElideRight
                            }
                        }
                        Accessible.role: Accessible.Button
                        Accessible.name: shotRow.modelData.label
                        Accessible.focusable: true
                        Accessible.focused: shotRow.activeFocus
                        MouseArea {
                            id: shotMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { shotRow.forceActiveFocus(); root.takeShot(shotRow.modelData.mode); }
                        }
                    }
                }
            }

            // Brightness + volume sliders
            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing
                visible: brightRow.visible || volRow.visible || micRow.visible

                Loader {
                    id: brightRow
                    Layout.fillWidth: true
                    active: cfg.showBrightness && root.st.brighthw === "1"
                    visible: active
                    sourceComponent: sliderRowComp
                    onLoaded: {
                        item.icon = "brightness";
                        item.tip = i18n("Brightness");
                        item.minimum = 0.01;
                        item.value = Qt.binding(() => Number(root.st.bright || 0) / 100);
                        item.userMoved.connect(v => root.setBrightness(v));
                    }
                }
                Loader {
                    id: volRow
                    Layout.fillWidth: true
                    active: cfg.showVolume && root.hasVolume
                    visible: active
                    sourceComponent: sliderRowComp
                    onLoaded: {
                        item.icon = Qt.binding(() => root.volumeIcon);
                        item.tip = i18n("Volume");
                        item.value = Qt.binding(() => root.muted ? 0 : root.volume);
                        item.iconClicked.connect(() => root.toggleMute());
                        item.userMoved.connect(v => {
                            // Dragging volume while muted un-mutes, like Windows 11;
                            // otherwise the thumb snaps back to 0 and looks dead.
                            if (root.muted && v > 0) {
                                root.hold("mute", "0");
                                root.sh("mute", root.refresh);
                            }
                            root.setVolume(v);
                        });
                    }
                }
                Loader {
                    id: micRow
                    Layout.fillWidth: true
                    active: cfg.showVolume && cfg.showMic && root.hasMic
                    visible: active
                    sourceComponent: sliderRowComp
                    onLoaded: {
                        item.icon = Qt.binding(() => root.micIcon);
                        item.tip = i18n("Microphone");
                        item.value = Qt.binding(() => root.micMuted ? 0 : root.micVolume);
                        item.iconClicked.connect(() => root.toggleMicMute());
                        item.userMoved.connect(v => {
                            if (root.micMuted && v > 0) {
                                root.hold("micmute", "0");
                                root.sh("micmute", root.refresh);
                            }
                            root.setMicVolume(v);
                        });
                    }
                }
            }

            // Audio devices + per-app output/input mixer (KDE audio applet)
            ColumnLayout {
                id: audioPanel
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                visible: cfg.showVolume && cfg.showAudio && root.hasVolume
                    && (root.sinks.length > 0 || (root.sources.length > 0 && cfg.showInput))

                PC3.ToolButton {
                    Layout.fillWidth: true
                    visible: root.sinks.length > 0
                    Accessible.name: i18n("Output device: %1", root.currentSinkDesc)
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        GlyphIcon {
                            source: root.deviceGlyph(root.currentSinkIcon)
                            breezeName: root.currentSinkIcon
                            iconTheme: cfg.iconTheme
                            Layout.preferredWidth: 18; Layout.preferredHeight: 18
                        }
                        PC3.Label {
                            Layout.fillWidth: true
                            text: root.currentSinkDesc || i18n("Output device")
                            elide: Text.ElideRight
                        }
                    }
                    QQC.ToolTip.visible: hovered
                    QQC.ToolTip.delay: 600
                    QQC.ToolTip.text: i18n("Output device: %1", root.currentSinkDesc)
                    onClicked: {
                        root.audioOpen = !root.audioOpen;
                        if (root.audioOpen) root.refreshAudio();
                    }
                }
                PC3.ToolButton {
                    Layout.fillWidth: true
                    visible: root.sources.length > 0 && cfg.showInput
                    Accessible.name: i18n("Input device: %1", root.currentSourceDesc)
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing
                        GlyphIcon {
                            source: root.deviceGlyph(root.currentSourceIcon)
                            breezeName: root.currentSourceIcon
                            iconTheme: cfg.iconTheme
                            Layout.preferredWidth: 18; Layout.preferredHeight: 18
                        }
                        PC3.Label {
                            Layout.fillWidth: true
                            text: root.currentSourceDesc || i18n("Input device")
                            elide: Text.ElideRight
                        }
                    }
                    QQC.ToolTip.visible: hovered && root.sources.length > 0
                    QQC.ToolTip.delay: 600
                    QQC.ToolTip.text: i18n("Input device: %1", root.currentSourceDesc)
                    onClicked: {
                        root.audioOpen = !root.audioOpen;
                        if (root.audioOpen) root.refreshAudio();
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.audioOpen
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
                            onClicked: root.audioOpen = false
                        }
                    }

                    PC3.Label {
                        visible: root.sinks.length > 0
                        Layout.fillWidth: true
                        text: i18n("Output devices")
                        font.weight: Font.Medium
                    }
                    Loader {
                        Layout.fillWidth: true
                        visible: root.sinks.length > 0
                        sourceComponent: deviceListComp
                        onLoaded: {
                            item.devices = Qt.binding(() => root.sinks);
                            item.fallbackIcon = "audio-card";
                            item.picked.connect(name => root.setSink(name));
                        }
                    }

                    PC3.Label {
                        visible: root.sources.length > 0
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        text: i18n("Input devices")
                        font.weight: Font.Medium
                    }
                    Loader {
                        Layout.fillWidth: true
                        visible: root.sources.length > 0
                        sourceComponent: deviceListComp
                        onLoaded: {
                            item.devices = Qt.binding(() => root.sources);
                            item.fallbackIcon = "audio-input-microphone";
                            item.picked.connect(name => root.setSource(name));
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        visible: root.streams.length > 0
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
                            onClicked: root.moveAllApps()
                        }
                    }
                    Repeater {
                        model: root.streams
                        delegate: Loader {
                            required property var modelData
                            Layout.fillWidth: true
                            sourceComponent: streamRowComp
                            onLoaded: {
                                item.info = Qt.binding(() => modelData);
                                item.devices = Qt.binding(() => root.sinks);
                                item.deviceIcon = "audio-card";
                                item.deviceLabel = "Output";
                                item.moveRequested.connect((idx, n) => root.moveStream(idx, n));
                                item.volChanged.connect((idx, v) => root.setStreamVol(idx, v));
                                item.muteToggled.connect(idx => root.toggleStreamMute(idx));
                            }
                        }
                    }

                    PC3.Label {
                        visible: root.recStreams.length > 0
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        text: i18n("Recording")
                        font.weight: Font.Medium
                    }
                    Repeater {
                        model: root.recStreams
                        delegate: Loader {
                            required property var modelData
                            Layout.fillWidth: true
                            sourceComponent: streamRowComp
                            onLoaded: {
                                item.info = Qt.binding(() => modelData);
                                item.devices = Qt.binding(() => root.sources);
                                item.deviceIcon = "audio-input-microphone";
                                item.deviceLabel = "Input";
                                item.appFallbackIcon = "mic";
                                item.activeIcon = "mic";
                                item.mutedIcon = "mic-off";
                                item.moveRequested.connect((idx, n) => root.moveRecStream(idx, n));
                                item.volChanged.connect((idx, v) => root.setRecVol(idx, v));
                                item.muteToggled.connect(idx => root.toggleRecMute(idx));
                            }
                        }
                    }
                }
            }

            // App tray icons
            Flow {
                Layout.fillWidth: true
                Layout.preferredHeight: childrenRect.height
                spacing: 4
                visible: cfg.showTray && root.trayItems.length > 0

                Repeater {
                    model: root.trayItems
                    delegate:                        Rectangle {
                        id: trayIcon
                        readonly property var item: modelData
                        readonly property int isz: Math.round(cfg.tileIconSize * 0.85 * root.dpiScale)
                        readonly property int pad: Math.round(8 * root.dpiScale)
                        width: isz + pad * 2; height: isz + pad * 2
                        radius: Math.round(6 * root.dpiScale)
                        color: tma.containsMouse ? root.tileBgHover : root.alpha(Kirigami.Theme.textColor, 0.04)
                        Accessible.role: Accessible.Button
                        Accessible.name: String(trayIcon.item.title || "")
                        Accessible.focusable: true
                        Accessible.focused: trayIcon.activeFocus
                        activeFocusOnTab: true
                        Keys.onSpacePressed: root.activateTray(trayIcon.item, Qt.LeftButton, 0, 0)
                        Keys.onReturnPressed: root.activateTray(trayIcon.item, Qt.LeftButton, 0, 0)
                        border.width: trayIcon.activeFocus ? 2 : 0
                        border.color: Kirigami.Theme.focusColor
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            source: String(trayIcon.item.icon).charAt(0) === "/" ? "file://" + trayIcon.item.icon : trayIcon.item.icon
                            width: trayIcon.isz; height: trayIcon.isz
                        }
                        MouseArea {
                            id: tma
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: mouse => root.activateTray(trayIcon.item, mouse.button, 0, 0)
                        }
                        QQC.ToolTip.visible: tma.containsMouse && String(trayIcon.item.title || "") !== ""
                        QQC.ToolTip.delay: 600
                        QQC.ToolTip.text: trayIcon.item.title || ""
                    }
                }
            }

            // Footer
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                visible: cfg.showFooter
                color: Kirigami.Theme.textColor
                opacity: 0.08
            }
            RowLayout {
                Layout.fillWidth: true
                visible: cfg.showFooter
                spacing: Kirigami.Units.smallSpacing

                GlyphIcon {
                    readonly property bool bat: root.hasBattery
                    source: bat ? root.batteryIcon : root.netIcon
                    iconTheme: cfg.iconTheme
                    Layout.preferredWidth: Math.round(18 * root.dpiScale)
                    Layout.preferredHeight: Math.round(18 * root.dpiScale)
                    Layout.leftMargin: Kirigami.Units.smallSpacing
                }
                PC3.Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    opacity: 0.85
                    font.weight: Font.Medium
                    text: root.hasBattery
                        ? root.st.bat + "%" + (root.st.charging === "1" ? "  ·  " + i18n("Charging") : "")
                        : (root.netName || i18n("Not connected"))
                }
                Loader {
                    sourceComponent: iconBtnComp
                    onLoaded: {
                        item.icon = "settings";
                        item.tip = i18n("System Settings");
                        item.clicked.connect(() => { root.expanded = false; root.sh("launch systemsettings"); });
                    }
                }
                Loader {
                    sourceComponent: iconBtnComp
                    onLoaded: {
                        item.icon = "power";
                        item.tip = i18n("Power");
                        item.clicked.connect(() => { root.expanded = false; root.sh("logout"); });
                    }
                }
            }
            }
        }

        // Tray icon context menu overlay
        Rectangle {
            id: menuOverlay
            anchors.fill: parent
            z: 50
            visible: root.menu !== null
            radius: 8
            color: Kirigami.Theme.backgroundColor

            MouseArea { anchors.fill: parent; onClicked: root.menu = null }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Kirigami.Units.smallSpacing * 2
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    visible: root.menu !== null && root.menu.stack.length > 0
                    Loader {
                        sourceComponent: iconBtnComp
                        onLoaded: {
                            item.icon = "chevron-left";
                            item.tip = i18n("Back");
                            item.clicked.connect(() => root.menuBack());
                        }
                    }
                    PC3.Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        font.bold: true
                        text: root.menu ? root.menu.title : ""
                    }
                }
                PC3.Label {
                    visible: root.menu !== null && root.menu.stack.length === 0
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.bold: true
                    text: root.menu ? root.menu.title : ""
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentHeight: menuCol.implicitHeight
                    clip: true

                    ColumnLayout {
                        id: menuCol
                        width: parent.width
                        spacing: 0
                        Repeater {
                            model: root.menu ? root.menu.items.filter(i => i.visible) : []
                            delegate: menuItemComp
                        }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------- tray menu item
    Component {
        id: menuItemComp
        Rectangle {
            id: mi
            readonly property var info: modelData
            Layout.fillWidth: true
            Layout.preferredHeight: info.type === "separator" ? 9 : 30
            radius: 4
            color: info.type !== "separator" && mima.containsMouse && info.enabled ? root.tileBgHover : "transparent"

            Rectangle {
                visible: mi.info.type === "separator"
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 4
                anchors.rightMargin: 4
                height: 1
                color: Kirigami.Theme.textColor
                opacity: 0.15
            }
            RowLayout {
                visible: mi.info.type !== "separator"
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                spacing: 8

                Kirigami.Icon {
                    visible: mi.info.icon !== ""
                    source: mi.info.icon
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    opacity: mi.info.enabled ? 1 : 0.4
                }
                PC3.Label {
                    Layout.fillWidth: true
                    text: mi.info.label
                    elide: Text.ElideRight
                    opacity: mi.info.enabled ? 1 : 0.4
                }
                GlyphIcon {
                    visible: mi.info.sub || mi.info.checked
                    source: mi.info.sub ? "chevron-right" : "check"
                    iconTheme: cfg.iconTheme
                    Layout.preferredWidth: 14
                    Layout.preferredHeight: 14
                    opacity: mi.info.enabled ? 0.9 : 0.4
                }
            }
            MouseArea {
                id: mima
                anchors.fill: parent
                hoverEnabled: true
                enabled: mi.info.type !== "separator" && mi.info.enabled
                onClicked: root.menuClick(mi.info)
            }
        }
    }

    // ------------------------------------------------------------- plasmoid API
    Plasmoid.icon: "preferences-system"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus
    preferredRepresentation: compactRepresentation
    toolTipMainText: i18n("Quick Settings")
    toolTipSubText: {
        const parts = [];
        if (root.netName) parts.push(root.netName);
        if (root.hasVolume) parts.push(i18n("Volume %1%", Math.round(root.volume * 100)) + (root.muted ? " (" + i18n("muted") + ")" : ""));
        if (root.hasBattery) parts.push(i18n("Battery %1%", root.st.bat));
        return parts.join("  ·  ");
    }
}