#!/usr/bin/env python3
"""Server-side integration probe for Liao Administrative System.

Runs on the Linux server, inserts temporary local sessions (deleted at the end),
exercises the real API/controller/systemd/NapCat/Docker paths, restores all
settings to defaults, and verifies the API is online again.
"""
import hashlib
import json
import os
import secrets
import sqlite3
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone

DB = "/opt/liao-admin/data/liao-admin.db"
API = "http://127.0.0.1:5180"
CTRL = "http://127.0.0.1:5181"
RUNTIME = "/opt/qqdiscord/koishi/data/liao-admin/runtime.json"
OWNER_ID = "924819012037263471"
OTHER_ID = "999999999999999901"


def now_str(offset_seconds=0):
    dt = datetime.now(timezone.utc) + timedelta(seconds=offset_seconds)
    return dt.strftime("%Y-%m-%d %H:%M:%S")


def token_hash(token):
    return hashlib.sha256(token.encode("utf-8")).hexdigest()


def request(method, url, token=None, body=None, timeout=75):
    data = json.dumps(body).encode("utf-8") if body is not None else None
    headers = {"Accept": "application/json"}
    if data is not None:
        headers["Content-Type"] = "application/json"
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8")
            return resp.status, (json.loads(raw) if raw.strip() else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8")
        try:
            parsed = json.loads(raw) if raw.strip() else {}
        except Exception:
            parsed = {"raw": raw[:200]}
        return e.code, parsed
    except Exception as e:
        return 0, {"exception": type(e).__name__ + ": " + str(e)[:200]}


def runtime():
    with open(RUNTIME, encoding="utf-8") as f:
        return json.load(f)


def check(cond, label, detail=""):
    if not cond:
        raise AssertionError(f"{label} {detail}")
    print(f"PASS {label}")


def main():
    con = sqlite3.connect(DB, timeout=15)
    con.execute("PRAGMA busy_timeout=15000")
    tokens = {"owner": secrets.token_urlsafe(32), "other": secrets.token_urlsafe(32)}
    created_user_ids = []
    token_hashes = []
    start_audit_id = con.execute("SELECT COALESCE(MAX(Id), 0) FROM audit_logs").fetchone()[0]
    now = now_str()
    expires = now_str(3600)
    try:
        for role, discord_id in (("owner", OWNER_ID), ("other", OTHER_ID)):
            cur = con.execute("SELECT Id FROM users WHERE DiscordId=?", (discord_id,))
            row = cur.fetchone()
            if row:
                uid = row[0]
            else:
                cur = con.execute(
                    "INSERT INTO users (DiscordId, Username, GlobalName, GuildNick, AvatarHash, CreatedAtUtc, UpdatedAtUtc, LastLoginAtUtc) "
                    "VALUES (?,?,?,?,?,?,?,?)",
                    (discord_id, "probe-" + role, "Probe " + role, "Probe " + role, None, now, now, now),
                )
                uid = cur.lastrowid
                created_user_ids.append(uid)
            session_hash = token_hash(tokens[role])
            token_hashes.append(session_hash)
            con.execute(
                "INSERT INTO sessions (UserId, TokenHash, CreatedAtUtc, ExpiresAtUtc, LastUsedAtUtc, LastRoleCheckAtUtc, RevokedAtUtc, Ip) "
                "VALUES (?,?,?,?,?,?,?,?)",
                (uid, session_hash, now, expires, now, now, None, "127.0.0.1"),
            )
        con.commit()

        owner = tokens["owner"]
        other = tokens["other"]

        status, data = request("GET", API + "/health")
        check(status == 200 and data.get("ok") is True, "api health", (status, data))
        status, data = request("GET", CTRL + "/health")
        check(status == 200 and data.get("mode") == "controller", "controller health", (status, data))

        status, me = request("GET", CTRL + "/me", owner)
        check(status == 200 and me.get("isOwner") is True and me.get("isAdmin") is True, "owner session + isOwner/isAdmin", (status, me))
        status, me2 = request("GET", CTRL + "/me", other)
        check(status == 200 and me2.get("isOwner") is False, "non-owner session", (status, me2))

        status, tr = request("GET", API + "/api/translation", owner)
        check(status == 200 and len(tr.get("pairs", [])) == 6, "translation state 6 pairs", (status, tr))
        print("  translation health available =", tr.get("serviceAvailable"), "provider =", tr.get("provider"))

        status, tr = request("PATCH", API + "/api/translation/pairs/en-zh", owner, {"enabled": False})
        check(status == 200 and any(p["key"] == "en-zh" and p["enabled"] is False for p in tr["pairs"]), "toggle en-zh off", (status, tr))
        check(runtime()["translation"]["pairs"]["en-zh"] is False, "runtime file reflects en-zh off")
        status, tr = request("PATCH", API + "/api/translation/pairs/en-zh", owner, {"enabled": True})
        check(status == 200 and runtime()["translation"]["pairs"]["en-zh"] is True, "toggle en-zh back on", (status, tr))

        status, tr = request("PATCH", API + "/api/translation/provider", owner, {"provider": "mymemory"})
        check(status == 200 and tr.get("provider") == "mymemory" and runtime()["translation"]["provider"] == "mymemory", "switch provider", (status, tr))
        status, tr = request("PATCH", API + "/api/translation/provider", owner, {"provider": "auto"})
        check(status == 200 and runtime()["translation"]["provider"] == "auto", "restore provider auto", (status, tr))

        status, it = request("GET", API + "/api/interop", owner)
        check(status == 200 and it.get("napcat", {}).get("running") is True, "napcat running", (status, it))
        check(it.get("qq", {}).get("online") is True, "linux qq online", (status, it.get("qq")))
        status, res = request("POST", API + "/api/interop/napcat/start", owner)
        check(status == 200 and res.get("success") is True and res.get("message") == "already_running", "napcat start endpoint (already running, no restart)", (status, res))
        status, res = request("POST", API + "/api/interop/qq/login", owner)
        check(status == 200 and res.get("success") is True and res.get("state", {}).get("qq", {}).get("online") is True, "qq login endpoint (already online, no restart)", (status, res))
        status, denied_qr = request("POST", API + "/api/interop/qq/qr", other)
        check(status == 403 and denied_qr.get("error", {}).get("code") == "OWNER_ONLY", "non-owner cannot create qr session", (status, denied_qr))
        status, qr = request("POST", API + "/api/interop/qq/qr", owner)
        check(status == 200 and qr.get("url", "").startswith("https://www.selfice.pw/las-api/qr/"), "owner qr session link", (status, qr))

        status, it = request("PATCH", API + "/api/interop/qq-discord", owner, {"enabled": False})
        check(status == 200 and it.get("qqDiscordEnabled") is False and runtime()["interop"]["qqDiscordEnabled"] is False, "toggle qq-discord off", (status, it))
        status, it = request("PATCH", API + "/api/interop/qq-discord", owner, {"enabled": True})
        check(status == 200 and runtime()["interop"]["qqDiscordEnabled"] is True, "restore qq-discord on", (status, it))
        status, it = request("PATCH", API + "/api/interop/discord-interconnect", owner, {"enabled": False})
        check(status == 200 and it.get("discordInterconnectEnabled") is False and runtime()["interop"]["discordInterconnectEnabled"] is False, "toggle discord interconnect off", (status, it))
        status, it = request("PATCH", API + "/api/interop/discord-interconnect", owner, {"enabled": True})
        check(status == 200 and runtime()["interop"]["discordInterconnectEnabled"] is True, "restore discord interconnect on", (status, it))

        status, oc = request("GET", API + "/api/october", owner)
        check(status == 200 and isinstance(oc.get("townWatchList"), list) and len(oc["townWatchList"]) > 0
              and isinstance(oc.get("nations"), list) and len(oc["nations"]) > 0
              and all(k in oc for k in ("townWatchEnabled", "townWatchActive", "reportEnabled", "reportActive", "responderEnabled", "responderActive")),
              "october exposes fine-grained switches and watch lists", (status, oc))
        for path, method, body, label in (
            ("/api/october/toggle", "POST", {"enabled": True}, "master toggle"),
            ("/api/october/town-watch/toggle", "POST", {"enabled": True}, "town-watch toggle"),
            ("/api/october/report/toggle", "POST", {"enabled": True}, "daily report toggle"),
            ("/api/october/responder/toggle", "POST", {"enabled": True}, "responder toggle"),
            ("/api/october/town-watch/list", "PUT", {"towns": ["Probe"]}, "town-watch list"),
            ("/api/october/nations", "PUT", {"nations": ["Probe"]}, "nations list"),
        ):
            status, denied = request(method, API + path, other, body)
            check(status == 403 and denied.get("error", {}).get("code") == "OWNER_ONLY", "non-owner cannot edit october " + label, (status, denied))

        status, st = request("GET", API + "/api/settings", owner)
        check(status == 200 and isinstance(st.get("renewal"), dict) and "expiryDate" in st["renewal"], "settings endpoint returns renewal block", (status, st))
        status, bad = request("PUT", API + "/api/settings/renewal", owner, {"expiryDate": "2027-02-30"})
        check(status == 400 and bad.get("error", {}).get("code") == "INVALID_EXPIRY_DATE", "invalid renewal date rejected", (status, bad))
        status, denied = request("PUT", API + "/api/settings/renewal", other, {"expiryDate": "2027-03-31"})
        check(status == 403 and denied.get("error", {}).get("code") == "OWNER_ONLY", "non-owner cannot edit renewal", (status, denied))

        status, up = request("GET", API + "/api/update/check?currentVersion=1.0.1&platform=windows", owner)
        check(status == 200 and up.get("configured") is True and up.get("latestVersion") == "1.0.1" and up.get("updateAvailable") is False
              and up.get("forceUpdate") is False,
              "update check reads GitHub v1.0.1 release and optional flag", (status, up))
        status, upa = request("GET", API + "/api/update/check?currentVersion=1.0.1&platform=android", owner)
        check(status == 200 and upa.get("configured") is True and (upa.get("downloadUrl") or "").lower().endswith(".apk"),
              "update check selects Android APK asset", (status, upa))
        # A lower client version must see the update; the marker controls whether
        # it is mandatory. v1.0.1 is published as an optional update.
        status, up_old = request("GET", API + "/api/update/check?currentVersion=1.0.0&platform=windows", owner)
        check(status == 200 and up_old.get("updateAvailable") is True and up_old.get("latestVersion") == "1.0.1"
              and up_old.get("forceUpdate") is False and (up_old.get("downloadUrl") or "").lower().endswith(".exe"),
              "v1.0.0 sees optional v1.0.1 update with Windows asset", (status, up_old))

        # Power switch: owner can stop, non-owner can start, owner can stop/start again.
        status, res = request("POST", CTRL + "/power/stop", owner, timeout=40)
        check(status == 200 and res.get("success") is True and res.get("online") is False, "owner stops api server", (status, res))
        status, dead = request("GET", API + "/health", timeout=5)
        check(status == 0, "api is unreachable after stop", (status, dead))
        status, ps = request("GET", CTRL + "/power/status", other)
        check(status == 200 and ps.get("online") is False, "controller still available while api is off", (status, ps))
        status, res = request("POST", CTRL + "/power/start", other, timeout=45)
        check(status == 200 and res.get("online") is True, "non-owner starts api server", (status, res))
        status, data = request("GET", API + "/health")
        check(status == 200 and data.get("ok") is True, "api healthy after non-owner start", (status, data))
        status, res = request("POST", CTRL + "/power/stop", other, timeout=40)
        check(status == 403 and res.get("error", {}).get("code") == "OWNER_ONLY", "non-owner cannot stop api server", (status, res))
        status, res = request("POST", CTRL + "/power/stop", owner, timeout=40)
        check(status == 200 and res.get("online") is False, "owner stops api again", (status, res))
        status, res = request("POST", CTRL + "/power/start", owner, timeout=45)
        check(status == 200 and res.get("online") is True, "owner starts api again", (status, res))
        status, data = request("GET", API + "/health")
        check(status == 200 and data.get("ok") is True, "api healthy at end", (status, data))
        status, ps = request("GET", CTRL + "/power/status", owner)
        check(status == 200 and ps.get("online") is True, "final power status online", (status, ps))

        # Restore runtime defaults explicitly in case a request failed mid-test.
        for pair in ("en-zh", "en-ja", "en-ko", "zh-ja", "zh-ko", "ja-ko"):
            request("PATCH", API + "/api/translation/pairs/" + pair, owner, {"enabled": True})
        request("PATCH", API + "/api/translation/provider", owner, {"provider": "auto"})
        request("PATCH", API + "/api/interop/qq-discord", owner, {"enabled": True})
        request("PATCH", API + "/api/interop/discord-interconnect", owner, {"enabled": True})
        rt = runtime()
        expected = {"en-zh": True, "en-ja": True, "en-ko": True, "zh-ja": True, "zh-ko": True, "ja-ko": True}
        check(rt["translation"]["pairs"] == expected and rt["translation"]["provider"] == "auto" and rt["interop"]["qqDiscordEnabled"] and rt["interop"]["discordInterconnectEnabled"], "runtime state restored to defaults")
        print("ALL INTEGRATION PROBES PASSED")
    finally:
        # Clean up ONLY what this probe created. Never delete an existing admin
        # user, their other sessions, or their audit history.
        for session_hash in token_hashes:
            con.execute("DELETE FROM sessions WHERE TokenHash=?", (session_hash,))
        for uid in created_user_ids:
            # If a real login arrived concurrently, keep the user row.
            remaining = con.execute("SELECT COUNT(*) FROM sessions WHERE UserId=?", (uid,)).fetchone()[0]
            if remaining == 0:
                con.execute("DELETE FROM users WHERE Id=?", (uid,))
        con.execute(
            "DELETE FROM audit_logs WHERE Id > ? AND ActorDiscordId IN (?,?)",
            (start_audit_id, OWNER_ID, OTHER_ID),
        )
        con.commit()
        con.close()


if __name__ == "__main__":
    try:
        main()
    except AssertionError as e:
        print("FAIL", e)
        sys.exit(1)
