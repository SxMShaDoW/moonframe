#!/usr/bin/env python3
"""Chorus team chat process provider (`app.chorus`).

Reads JSON-line commands (`{"from": ..., "message": ...}`) from stdin and
publishes the full normalized workspace snapshot to stdout whenever state
changes. Ships with an instant scripted Demo Mode (`seed.py`) and local JSON
persistence; swap this provider later to connect a real chat backend without
touching any Luau UI code.
"""

import json
import os
import re
import select
import signal
import sys
import time

from commands import handle, next_id, now_label
from seed import make_seed
from snapshot import find_message, member_of, out

signal.signal(signal.SIGPIPE, signal.SIG_DFL)

HOME = os.environ.get("HOME", "")
_xdg = os.environ.get("XDG_DATA_HOME", "")
_profile = re.sub(rb"[^A-Za-z0-9_-]", b"-", os.environb.get(b"MOONFRAME_PROFILE", b"chorus"))
DATA = (_xdg if _xdg.startswith("/") else HOME + "/.local/share") + "/moonframe/" + _profile.decode()
FILE = DATA + "/state.json"

SCRIPTED_REPLIES = [
    ("maya", "Love that direction! Just updated the Figma frame to match."),
    ("kenji", "Checked the build graph — zero extra deps when `chat-ui` is off."),
    ("elena", "Added that to the launch checklist and pinned it for the team."),
    ("priya", "Looks super crisp in both light and dark themes!"),
    ("marcus", "CI is green across macOS, Linux, Windows, and Rune."),
]


def encode(value):
    return json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(",", ":"))


def read_json(path):
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return None


class Runtime:
    def __init__(self):
        self.store = {}
        self.pending_replies = []
        self.toast_until = 0.0
        self.last_tick = time.time()
        self.typing_phase = 1
        self.reply_cursor = 0
        self.sim_cursor = 0

    def next_sim_index(self):
        idx = self.sim_cursor
        self.sim_cursor += 1
        return idx

    def load(self):
        loaded = read_json(FILE)
        if isinstance(loaded, dict) and isinstance(loaded.get("channels"), dict) and isinstance(loaded.get("members"), dict):
            self.store = loaded
            # Clear ephemeral fields whose timers do not survive restarts.
            self.store["typing"] = {}
            self.store["toast"] = None
            self.store["focused_message_id"] = None
            self.store["focused_reply_id"] = None
            self.store.setdefault("focus_seq", 0)
        else:
            self.store = make_seed()
            self.save()

    def save(self):
        try:
            os.makedirs(DATA, exist_ok=True)
            persisted = dict(self.store)
            persisted["typing"] = {}
            persisted["toast"] = None
            with open(FILE + ".tmp", "w", encoding="utf-8") as fh:
                fh.write(json.dumps(persisted, sort_keys=True, ensure_ascii=False, indent=2) + "\n")
            os.rename(FILE + ".tmp", FILE)
        except OSError:
            pass

    def set_toast(self, text, tone="accent", seconds=4.0):
        self.store["toast"] = {"id": next_id(self.store, "toast"), "text": text, "tone": tone}
        self.toast_until = time.time() + seconds

    def _sync_typing(self):
        typing = {}
        for item in self.pending_replies:
            cid = item["channel_id"]
            name = member_of(self.store, item["author_id"])["name"]
            names = typing.setdefault(cid, [])
            if name not in names:
                names.append(name)
        self.store["typing"] = typing

    def clear_pending_replies(self):
        self.pending_replies = []
        self.store["typing"] = {}

    def schedule_reply(self, channel_id, thread_id=None, author_id=None, body=None):
        if not self.store.get("demo_mode"):
            return
        if author_id is None or body is None:
            author_id, body = SCRIPTED_REPLIES[self.reply_cursor % len(SCRIPTED_REPLIES)]
            self.reply_cursor += 1
        self.pending_replies.append({
            "channel_id": channel_id,
            "thread_id": thread_id,
            "author_id": author_id,
            "body": body,
            "due": time.time() + 1.4,
        })
        self._sync_typing()

    def any_audio_playing(self):
        for msgs in self.store.get("messages", {}).values():
            for m in msgs:
                a = m.get("audio")
                if isinstance(a, dict) and a.get("playing"):
                    return True
        return False

    def has_active_timer(self):
        if self.pending_replies or self.store.get("toast") or self.any_audio_playing():
            return True
        h = self.store.get("huddle")
        return isinstance(h, dict) and bool(h.get("connected")) and bool(self.store.get("demo_mode"))

    def step(self):
        now = time.time()
        changed = False

        if self.store.get("toast") and self.toast_until and now >= self.toast_until:
            self.store["toast"] = None
            self.toast_until = 0.0
            changed = True

        if self.pending_replies:
            self.typing_phase = (self.typing_phase % 3) + 1
            changed = True
            due_now = [r for r in self.pending_replies if now >= r["due"]]
            if due_now:
                self.pending_replies = [r for r in self.pending_replies if now < r["due"]]
                for item in due_now:
                    cid = item["channel_id"]
                    tid = item.get("thread_id")
                    aid = item["author_id"]
                    body = item["body"]
                    now_ts = int(now)
                    if tid:
                        parent = find_message(self.store, cid, tid)
                        if parent:
                            thread = parent.setdefault("thread", {"unread": False, "last_reply": "just now", "replies": []})
                            thread["replies"].append({
                                "id": next_id(self.store, "t"),
                                "author_id": aid,
                                "ts": now_ts,
                                "date": "Today",
                                "time": now_label(),
                                "body": body,
                                "reactions": [],
                            })
                            thread["last_reply"] = "just now"
                    else:
                        self.store["messages"].setdefault(cid, []).append({
                            "id": next_id(self.store, "m"),
                            "entry": "message",
                            "author_id": aid,
                            "ts": now_ts,
                            "date": "Today",
                            "time": now_label(),
                            "short_time": now_label(),
                            "body": body,
                            "reactions": [{"emoji": "👍", "count": 1, "mine": False}],
                        })
                self._sync_typing()
                self.save()

        dt = now - self.last_tick
        tick_interval = 1.0 if (self.store.get("view") == "stage" or self.any_audio_playing()) else 5.0
        if dt >= tick_interval:
            self.last_tick = now
            for msgs in self.store.get("messages", {}).values():
                for m in msgs:
                    a = m.get("audio")
                    if isinstance(a, dict) and a.get("playing"):
                        dur = max(1.0, float(a.get("duration", 42)))
                        spd = float(a.get("speed", 1.0))
                        el = float(a.get("elapsed", 0)) + dt * spd
                        if el >= dur:
                            a["elapsed"] = dur
                            a["progress"] = 1.0
                            a["playing"] = False
                        else:
                            a["elapsed"] = round(el, 1)
                            a["progress"] = round(el / dur, 3)
                        changed = True

            h = self.store.get("huddle")
            if isinstance(h, dict) and h.get("connected") and self.store.get("demo_mode"):
                h["elapsed_seconds"] = int(h.get("elapsed_seconds", 0)) + max(1, int(round(dt)))
                vc = next((v for v in self.store.get("voice_channels", []) if v["id"] == h.get("channel_id")), None)
                if vc:
                    eligible = [p for p in vc.get("participants", []) if not p.get("muted") and p["id"] != "alex"]
                    if eligible:
                        idx = (h["elapsed_seconds"] // 5) % len(eligible)
                        for i, p in enumerate(eligible):
                            p["speaking"] = (i == idx)
                changed = True

        return changed

    def receive(self, line):
        try:
            value = json.loads(line.decode("utf-8"))
            encode(value).encode("utf-8")
        except ValueError:
            return
        msg = value.get("message") if isinstance(value, dict) else None
        if isinstance(msg, dict):
            handle(self.store, msg, self)


def main():
    rt = Runtime()
    rt.load()
    last = ""
    buf = b""
    stdin = sys.stdin.fileno()
    while True:
        rt.step()
        line = encode(out(rt.store, rt.typing_phase))
        if line != last:
            sys.stdout.buffer.write(line.encode("utf-8") + b"\n")
            sys.stdout.buffer.flush()
            last = line
        wait = 0.25 if rt.pending_replies else (1.0 if rt.has_active_timer() else 30.0)
        ready, _, _ = select.select([stdin], [], [], wait)
        if ready:
            try:
                got = os.read(stdin, 65536)
            except OSError:
                got = b""
            if not got:
                sys.exit(0)
            buf += got
            while b"\n" in buf:
                raw, buf = buf.split(b"\n", 1)
                rt.receive(raw)


if __name__ == "__main__":
    main()
