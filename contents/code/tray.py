#!/usr/bin/env python3
"""Minimal StatusNotifierItem bridge for the Win11 tray widget.

  tray.py list                           -> JSON [{svc, path, title, icon, status}]
  tray.py activate SVC PATH X Y           -> left click
  tray.py context SVC PATH X Y            -> right click (ContextMenu)

IconPixmap arrays are decoded to cached PNGs for apps that don't provide a
themed IconName; tray items are ordered by title so the quick-settings row is
stable. ponytail: dbusmenu support only for items exposing Menu (see cmd_menu).
"""
import hashlib
import json
import os
import struct
import subprocess
import sys
import zlib

W = "org.kde.StatusNotifierWatcher"
WP = "/StatusNotifierWatcher"
SNI = "org.kde.StatusNotifierItem"


def bus(*args, as_json=True):
    cmd = ["busctl", "--user", "--timeout=1"]
    if as_json:
        cmd.append("--json=short")
    cmd += [str(a) for a in args]
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=3)
    except Exception:
        return None
    if r.returncode:
        return None
    if not as_json:
        return r.stdout
    try:
        return json.loads(r.stdout)
    except Exception:
        return None


def data(v):
    while isinstance(v, dict) and "data" in v:
        v = v["data"]
    return v


def prop(svc, path, name):
    return data(bus("get-property", svc, path, SNI, name))


def _png(path, w, h, argb):
    """Write RGBA PNG from SNI ARGB32 big-endian pixels using stdlib only."""
    stride = w * 4
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        row = argb[y * stride:(y + 1) * stride]
        for x in range(0, len(row), 4):
            a, r, g, b = row[x], row[x + 1], row[x + 2], row[x + 3]
            raw.extend((r, g, b, a))

    def chunk(tag, body):
        return (struct.pack(">I", len(body)) + tag + body
                + struct.pack(">I", zlib.crc32(tag + body) & 0xFFFFFFFF))

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    png += chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "wb") as f:
        f.write(png)
    os.replace(tmp, path)


def icon_for(svc, path, title, icon):
    generic = icon == "application-x-executable"
    # app-provided icon theme path (IconThemePath + IconName)
    theme_path = prop(svc, path, "IconThemePath") or ""
    if isinstance(theme_path, str) and theme_path and icon and not icon.startswith("/"):
        cand = os.path.join(theme_path, icon + ".png")
        if os.path.isfile(cand):
            return cand
    if icon and icon.startswith("/") and os.path.isfile(icon):
        return icon
    if not generic and theme_path is None:
        return icon
    pix = prop(svc, path, "IconPixmap")
    if isinstance(pix, list) and pix:
        best = None
        for entry in pix:
            try:
                w, h, raw = int(entry[0]), int(entry[1]), entry[2]
            except Exception:
                continue
            if w > 0 and h > 0 and isinstance(raw, list) and len(raw) >= w * h * 4:
                if best is None or w * h > best[0] * best[1]:
                    best = (w, h, raw)
        if best:
            w, h, raw = best
            key = hashlib.md5((svc + path + title + str(w) + "x" + str(h)).encode()).hexdigest()[:16]
            out = os.path.expanduser("~/.cache/win11-quick-settings/tray-" + key + ".png")
            if not os.path.isfile(out):
                _png(out, w, h, [int(v) & 0xFF for v in raw])
            return out
    return icon or "application-x-executable"


def cmd_list():
    names = data(bus("get-property", W, WP, W, "RegisteredStatusNotifierItems")) or []
    out = []
    for n in names:
        if "/" not in n:
            continue
        svc, rest = n.split("/", 1)
        path = "/" + rest
        title = prop(svc, path, "Title") or prop(svc, path, "Id") or svc
        icon = prop(svc, path, "IconName") or "application-x-executable"
        icon = icon_for(svc, path, title, icon) if icon == "application-x-executable" else icon_for(svc, path, title, icon)
        menu = prop(svc, path, "Menu") or ""
        out.append({
            "svc": svc,
            "path": path,
            "title": title,
            "icon": icon,
            "status": prop(svc, path, "Status") or "Active",
            "menu": "" if menu == "/" else menu,
        })
    out.sort(key=lambda x: str(x.get("title", "")).lower())
    print(json.dumps(out))


def cmd_click(svc, path, method, x, y):
    r = bus("call", svc, path, SNI, method, "ii", x, y, as_json=False)
    print("ok" if r is not None else "fail")


# ------------------------------------------------------------------ dbusmenu
MENU = "com.canonical.dbusmenu"
M_PROPS = ["label", "enabled", "visible", "type", "toggle-type", "toggle-state",
           "children-display", "icon-name"]


def parse_menu(node):
    node = data(node)
    nid, props, kids = node[0], node[1], node[2]

    def p(k):
        v = props.get(k)
        return data(v) if isinstance(v, dict) else v

    label = p("label")
    return {
        "id": nid,
        "label": label.replace("_", "") if isinstance(label, str) else "",
        "enabled": p("enabled") is not False,
        "visible": p("visible") is not False,
        "type": p("type") or "standard",
        "toggle": p("toggle-type") or "",
        "checked": p("toggle-state") == 1,
        "icon": p("icon-name") or "",
        "sub": p("children-display") == "submenu",
        "children": [parse_menu(k) for k in (kids or [])],
    }


def cmd_menu(svc, path):
    bus("call", svc, path, MENU, "AboutToShow", "i", 0)
    r = bus("call", svc, path, MENU, "GetLayout", "iias", 0, 10, len(M_PROPS), *M_PROPS)
    d = data(r)
    if not isinstance(d, list) or len(d) < 2:
        print("[]")
        return
    root = parse_menu(d[1])
    print(json.dumps(root["children"]))


def cmd_event(svc, path, mid):
    r = subprocess.run(
        ["dbus-send", "--session", "--print-reply", "--dest=" + svc, path,
         MENU + ".Event", "int32:" + str(mid), "string:clicked",
         "variant:boolean:true", "uint32:0"],
        capture_output=True, text=True, timeout=5)
    print("ok" if r.returncode == 0 else "fail")


def main(a):
    if a and a[0] == "list":
        cmd_list()
    elif len(a) >= 5 and a[0] in ("activate", "context"):
        cmd_click(a[1], a[2], "Activate" if a[0] == "activate" else "ContextMenu", a[3], a[4])
    elif len(a) >= 3 and a[0] == "menu":
        cmd_menu(a[1], a[2])
    elif len(a) >= 4 and a[0] == "event":
        cmd_event(a[1], a[2], a[3])


if __name__ == "__main__":
    main(sys.argv[1:])
