"""One request per process. No Wi-Fi secrets in arguments, output or logs."""
import json
import subprocess
import sys
import gi
gi.require_version("NM", "1.0")
from gi.repository import NM, GLib

Flags = getattr(NM, "80211ApSecurityFlags")


def security(ap):
    flags = ap.get_rsn_flags() | ap.get_wpa_flags()
    if flags & Flags.KEY_MGMT_802_1X:
        return "Enterprise"
    if flags & Flags.KEY_MGMT_SAE:
        return "WPA3"
    if flags & Flags.KEY_MGMT_PSK:
        return "WPA2" if ap.get_rsn_flags() else "WPA"
    if flags & Flags.KEY_MGMT_OWE:
        return "Enhanced open"
    return "Advanced" if flags or ap.get_flags() & 1 else "Open"


def ssid(obj):
    raw = obj.get_ssid()
    return raw.get_data().decode("utf8", "replace") if raw else ""


def snapshot(client, dev, profiles):
    active = dev.get_active_access_point()
    current = dev.get_active_connection()
    ip = dev.get_ip4_config()
    addresses = [a.get_address() for a in ip.get_addresses()] if ip else []
    aps = {}
    saved = []
    for ap in dev.get_access_points():
        name = ssid(ap)
        if not name:
            continue
        kind = security(ap)
        connected = ap == active
        key = (name, kind)
        if key in aps and (aps[key]["connected"] or
                           (not connected and aps[key]["signal"] >= ap.get_strength())):
            continue
        profile = next((u for u, c in profiles.items() if ap.connection_valid(c)), "")
        if connected and current:
            profile = current.get_uuid()
        aps[key] = dict(name=name, signal=ap.get_strength(), security=kind,
                        connected=connected, path=ap.get_path(), uuid=profile)
    for uid, connection in profiles.items():
        name = ssid(connection.get_setting_wireless()) or connection.get_id()
        saved.append(dict(name=name, profile=connection.get_id(), uuid=uid,
                          connected=bool(current and current.get_uuid() == uid)))
    return dict(enabled=client.wireless_get_enabled(), hardware=client.wireless_hardware_get_enabled(),
                device=dev.get_iface(), ip=", ".join(addresses),
                nearby=sorted(aps.values(), key=lambda a: (not a["connected"], -a["signal"])),
                saved=sorted(saved, key=lambda s: s["name"].casefold()))


def new_connection(ap, password):
    kind = security(ap)
    if kind not in ("Open", "WPA", "WPA2", "WPA3"):
        raise ValueError("Use Advanced for this network's authentication settings.")
    con = NM.SimpleConnection.new()
    basic = NM.SettingConnection.new()
    basic.props.id = ssid(ap)
    basic.props.type = "802-11-wireless"
    basic.props.uuid = NM.utils_uuid_generate()
    con.add_setting(basic)
    wifi = NM.SettingWireless.new()
    wifi.props.ssid = ap.get_ssid()
    con.add_setting(wifi)
    if kind != "Open":
        if not password:
            raise ValueError("Enter the Wi-Fi password.")
        sec = NM.SettingWirelessSecurity.new()
        sec.props.key_mgmt = "sae" if kind == "WPA3" else "wpa-psk"
        sec.props.psk = password
        con.add_setting(sec)
    return con


def join(client, dev, request):
    ap = next((a for a in dev.get_access_points() if a.get_path() == request["path"]), None)
    if not ap or ssid(ap) != request["name"] or security(ap) != request["security"]:
        raise ValueError("Network changed. Refresh and try again.")
    con = new_connection(ap, request.get("password", ""))
    loop = GLib.MainLoop()
    ok = False

    def state_changed(active, state, *_):
        nonlocal ok
        if state in (NM.ActiveConnectionState.ACTIVATED, NM.ActiveConnectionState.DEACTIVATED):
            ok = state == NM.ActiveConnectionState.ACTIVATED
            loop.quit()

    def started(obj, result, *_):
        try:
            active = obj.add_and_activate_connection_finish(result)
            active.connect("state-changed", state_changed)
            state_changed(active, active.get_state())
        except GLib.Error:
            loop.quit()

    GLib.timeout_add_seconds(35, loop.quit)
    client.add_and_activate_connection_async(con, dev, ap.get_path(), None, started, None)
    loop.run()
    if not ok:
        raise ValueError("Could not connect. Check the password and signal. Edit saved details in Advanced.")


def handle(req):
    client = NM.Client.new(None)
    dev = next((d for d in client.get_devices() if isinstance(d, NM.DeviceWifi)), None)
    if not dev:
        raise ValueError("No Wi-Fi adapter detected.")
    profiles = {c.get_uuid(): c for c in client.get_connections() if c.get_setting_wireless()}
    op = req["op"]
    iface = dev.get_iface()
    if op == "read":
        return snapshot(client, dev, profiles)
    if op == "join":
        join(client, dev, req)
    else:
        if op in ("forget", "activate") and req.get("uuid") not in profiles:
            raise ValueError("Saved profile changed. Refresh the list.")
        commands = {
            "scan": ["device", "wifi", "rescan", "ifname", iface],
            "on": ["radio", "wifi", "on"], "off": ["radio", "wifi", "off"],
            "disconnect": ["device", "disconnect", iface],
            "forget": ["connection", "delete", "uuid", req.get("uuid", "")],
            "activate": ["connection", "up", "uuid", req.get("uuid", ""), "ifname", iface],
        }
        result = subprocess.run(["nmcli", "--wait", "30", *commands[op]],
                                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=34)
        if result.returncode:
            if op == "scan":
                raise ValueError("Scan unavailable. Wait a few seconds and refresh.")
            raise ValueError("NetworkManager could not " + op + ". Check radio state and saved settings.")
    return {"done": op}


if __name__ == "__main__":
    try:
        print(json.dumps(handle(json.loads(sys.stdin.readline()))))
    except ValueError as error:
        print(json.dumps({"error": str(error)}))
    except Exception:
        print(json.dumps({"error": "Could not reach NetworkManager. Try again or open Advanced."}))
