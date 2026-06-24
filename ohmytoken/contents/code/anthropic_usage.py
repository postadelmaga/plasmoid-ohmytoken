#!/usr/bin/env python3
"""Downloads real Claude usage limits from Anthropic.

Fetches the official usage endpoint used by Claude Code's /usage command, the
same way the standalone "Claude Usage" KDE widget does: present a
`claude-code/<version>` User-Agent, poll at most every FETCH_TTL seconds, and on
a 429 back off (retry-after + 10s, else 5→10→15 min). The last good result is
cached on disk and served during back-off so the limits stay visible.
"""

import json
import os
import re
import subprocess
import time
from datetime import datetime
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError

CREDS = os.path.expanduser("~/.claude/.credentials.json")
USAGE_URL = "https://api.anthropic.com/api/oauth/usage"

CACHE_DIR = os.path.join(
    os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache")), "ohmytoken")
CACHE_FILE = os.path.join(CACHE_DIR, "anthropic_usage.json")

FETCH_TTL = 300        # seconds: normal spacing between network calls (≈ 5 min, like Claude Usage)
BACKOFF_STEP = 300     # seconds: 429 back-off grows 5 → 10 → 15 min …
BACKOFF_CAP = 900      # seconds: … capped at 15 min
RETRY_BUFFER = 10      # seconds added to a server-provided retry-after

now_ms = int(time.time() * 1000)


def _iso_to_ms(ts):
    if not ts:
        return 0
    try:
        return int(datetime.fromisoformat(ts.replace("Z", "+00:00")).timestamp() * 1000)
    except Exception:
        return 0


def _block(obj):
    if not isinstance(obj, dict):
        return None
    return {
        "percent": round(obj.get("utilization") or 0),
        "resets_at_ms": _iso_to_ms(obj.get("resets_at")),
    }


def _read_state():
    try:
        with open(CACHE_FILE) as f:
            s = json.load(f)
            return s if isinstance(s, dict) else {}
    except Exception:
        return {}


def _write_state(state):
    try:
        os.makedirs(CACHE_DIR, exist_ok=True)
        with open(CACHE_FILE, "w") as f:
            json.dump(state, f)
    except Exception:
        pass


def _user_agent(state):
    """Mimic Claude Code: 'claude-code/<version>'. Detect once, then cache."""
    ua = state.get("ua")
    if ua:
        return ua
    try:
        r = subprocess.run(["claude", "--version"], capture_output=True, text=True, timeout=3)
        m = re.match(r"\s*(\d+\.\d+\.\d+)", r.stdout or "")
        if m:
            ua = "claude-code/" + m.group(1)
            state["ua"] = ua  # cache the real version
            return ua
    except Exception:
        pass
    lt = time.localtime(now_ms / 1000)
    return "claude-code/%d.%d.%d" % (lt.tm_year, lt.tm_mon, lt.tm_mday)


def _emit(good, error):
    if good:
        out = dict(good)
        out["stale"] = True
        out["error"] = error
        print(json.dumps(out))
    else:
        print(json.dumps({"ok": False, "error": error}))


def _parse(data):
    severity = {}
    active_kind = ""
    for lim in (data.get("limits") or []):
        sev = lim.get("severity") or "normal"
        if lim.get("kind") == "session":
            severity["session"] = sev
        elif lim.get("kind") == "weekly_all":
            severity["weekly"] = sev
            if lim.get("is_active"):
                active_kind = "weekly"
        elif lim.get("kind") == "weekly_scoped":
            scope = (lim.get("scope") or {}).get("model") or {}
            severity["weekly_" + (scope.get("display_name") or "").lower()] = sev

    out = {
        "ok": True,
        "stale": False,
        "fetched_ms": now_ms,
        "session": _block(data.get("five_hour")),
        "weekly": _block(data.get("seven_day")),
        "weekly_opus": _block(data.get("seven_day_opus")),
        "weekly_sonnet": _block(data.get("seven_day_sonnet")),
        "severity": severity,
        "active": active_kind,
    }

    spend = data.get("spend") or {}
    if spend.get("enabled"):
        cap = ((spend.get("cap") or {}).get("money") or {})
        out["spend"] = {
            "percent": round(spend.get("percent") or 0),
            "used_minor": (spend.get("used") or {}).get("amount_minor", 0),
            "limit_minor": cap.get("amount_minor", 0),
            "currency": cap.get("currency", ""),
            "exponent": cap.get("exponent", 2),
        }
    return out


def main():
    state = _read_state()
    good = state.get("good")  # last successful payload, or None

    # Serve a fresh good result without touching the network.
    if good and 0 <= now_ms - good.get("fetched_ms", 0) < FETCH_TTL * 1000:
        print(json.dumps(good))
        return

    # Honor a 429 back-off window.
    if now_ms < state.get("cooldown_until_ms", 0):
        _emit(good, "rate limited — backing off")
        return

    # Normal spacing: at most one network attempt per FETCH_TTL.
    if 0 <= now_ms - state.get("last_attempt_ms", 0) < FETCH_TTL * 1000:
        _emit(good, "throttled")
        return

    try:
        with open(CREDS) as f:
            oauth = json.load(f).get("claudeAiOauth", {})
        token = oauth.get("accessToken", "")
        if not token:
            return _emit(good, "No OAuth access token")
    except Exception:
        return _emit(good, "No Claude credentials found")

    state["last_attempt_ms"] = now_ms
    _write_state(state)  # record attempt up front so concurrent runs don't pile on

    req = Request(USAGE_URL, headers={
        "Authorization": "Bearer " + token,
        "anthropic-beta": "oauth-2025-04-20",
        "Content-Type": "application/json",
        "User-Agent": _user_agent(state),
    })
    try:
        with urlopen(req, timeout=15) as resp:
            data = json.loads(resp.read())
    except HTTPError as e:
        if e.code == 429:
            try:
                retry_after = int(e.headers.get("Retry-After", "0"))
            except Exception:
                retry_after = 0
            if retry_after > 0:
                cooldown = retry_after + RETRY_BUFFER
            else:
                state["rl_count"] = state.get("rl_count", 0) + 1
                cooldown = min(state["rl_count"] * BACKOFF_STEP, BACKOFF_CAP)
            state["cooldown_until_ms"] = now_ms + cooldown * 1000
            _write_state(state)
            return _emit(good, "rate limited (429) — retrying in %ds" % cooldown)
        msg = "Token expired — open Claude Code to refresh" if e.code == 401 \
            else "HTTP %d from usage API" % e.code
        return _emit(good, msg)
    except (URLError, Exception):
        return _emit(good, "Could not reach Anthropic usage API")

    out = _parse(data)
    state["good"] = out
    state["rl_count"] = 0
    state.pop("cooldown_until_ms", None)
    _write_state(state)
    print(json.dumps(out))


if __name__ == "__main__":
    main()
