#!/usr/bin/env python3
"""Minimal StatusNotifierItem bridge for the Win11 tray widget.

  tray.py list                           -> JSON [{svc, path, title, icon, status}]
  tray.py activate SVC PATH X Y           -> left click
  tray.py context SVC PATH X Y            -> right click (ContextMenu)

ponytail: no dbusmenu, no IconPixmap decoding — theme IconName only, apps that
ship pixmap-only icons fall back to a generic icon. Add dbusmenu when an app's
right-click menu matters.
"""
import json
import subprocess
import sys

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
        menu = prop(svc, path, "Menu") or ""
        out.append({
            "svc": svc,
            "path": path,
            "title": title,
            "icon": icon,
            "status": prop(svc, path, "Status") or "Active",
            "menu": "" if menu == "/" else menu,
        })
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
