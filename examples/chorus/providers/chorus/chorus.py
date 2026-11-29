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
from datetime import datetime

from seed import make_seed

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

SIM_MESSAGES = [
    ("maya", "Just uploaded a fresh dark/light contrast pass — let me know how the indigo pills look!"),
    ("kenji", "Heads up: `providers/chorus` contract is frozen so we can plug in a real WebSocket transport next."),
    ("elena", "Quick reminder: we're doing a 10-minute demo walkthrough in Design Lounge shortly."),
    ("priya", "Updated the emoji reaction hover states so they feel snappier in compact mode."),
]

store = None
pending_reply = None  # {"channel_id", "author_id", "body", "due", "thread_id", "mention"}
toast_until = 0.0
last_tick = time.time()
typing_phase = 1
reply_cursor = 0
sim_cursor = 0


def encode(value):
    return json.dumps(value, sort_keys=True, ensure_ascii=False, separators=(",", ":"))


def now_label():
    return datetime.now().strftime("%-I:%M %p")


def next_id(prefix="m"):
    n = int(store.get("next_id", 100)) + 1
    store["next_id"] = n
    return f"{prefix}{n}"


def fmt_duration(seconds):
    total = max(0, int(seconds))
    mins, secs = divmod(total, 60)
    return f"{mins}:{secs:02d}"


def set_toast(text, tone="accent", seconds=4.0):
    global toast_until
    store["toast"] = {"id": next_id("toast"), "text": text, "tone": tone}
    toast_until = time.time() + seconds


def read_json(path):
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return None


def save():
    try:
        os.makedirs(DATA, exist_ok=True)
        with open(FILE + ".tmp", "w", encoding="utf-8") as fh:
            fh.write(json.dumps(store, sort_keys=True, ensure_ascii=False, indent=2) + "\n")
        os.rename(FILE + ".tmp", FILE)
    except OSError:
        pass


def load():
    global store
    loaded = read_json(FILE)
    if isinstance(loaded, dict) and isinstance(loaded.get("channels"), dict) and isinstance(loaded.get("members"), dict):
        store = loaded
    else:
        store = make_seed()
        save()


def member_of(mid):
    return store["members"].get(mid) or {
        "id": mid or "unknown",
        "name": mid or "Unknown",
        "handle": mid or "unknown",
        "status": "offline",
        "avatar_color": "#5b8def",
    }


def workspace_of(wid):
    for ws in store.get("workspaces", []):
        if ws["id"] == wid:
            return ws
    for folder in store.get("folders", []):
        for ws in folder.get("items", []):
            if ws["id"] == wid:
                return ws
    return store["workspaces"][0] if store.get("workspaces") else {"id": "hq", "name": "Moonframe HQ", "initial": "MH"}


def find_message(channel_id, message_id):
    for item in store["messages"].get(channel_id, []):
        if item.get("id") == message_id:
            return item
    return None


def active_channel_id():
    cid = store.get("channel_id")
    if cid in store["channels"]:
        return cid
    wid = store.get("workspace_id", "hq")
    for ch in store["channels"].values():
        if ch.get("workspace_id") == wid and ch.get("joined") and not ch.get("is_dm"):
            store["channel_id"] = ch["id"]
            return ch["id"]
    return next(iter(store["channels"]))


def enrich_message(raw):
    if raw.get("entry") != "message":
        return raw
    author = member_of(raw.get("author_id"))
    enriched = dict(raw)
    enriched["author"] = author["name"]
    enriched["avatar_color"] = author.get("avatar_color")
    enriched["color"] = author.get("color")
    enriched["badge"] = author.get("badge")
    enriched["badge_tone"] = author.get("badge_tone")
    thread = raw.get("thread")
    if isinstance(thread, dict):
        replies = thread.get("replies", [])
        seen = []
        participants = []
        for rep in replies:
            aid = rep.get("author_id")
            if aid and aid not in seen:
                seen.append(aid)
                m = member_of(aid)
                participants.append({"name": m["name"], "color": m.get("avatar_color")})
        enriched["thread_summary"] = {
            "count": len(replies),
            "last_reply": thread.get("last_reply", "just now"),
            "unread": bool(thread.get("unread")),
            "participants": participants,
        }
    return enriched


def build_search():
    cfg = store.get("search", {})
    query = (cfg.get("query") or "").strip()
    tokens = cfg.get("tokens") or []
    sort = cfg.get("sort") or "newest"
    q_low = query.lower()

    in_chan = None
    from_user = None
    has_file = False
    for tok in tokens:
        k = (tok.get("key") or "").lower()
        v = (tok.get("value") or "").lstrip("#@").lower()
        if k == "in":
            in_chan = v
        elif k == "from":
            from_user = v
        elif k == "has" and v in ("file", "attachment", "media", "embed"):
            has_file = True

    results = []
    order = 0
    for cid, ch in store["channels"].items():
        if in_chan and in_chan not in ch["name"].lower():
            continue
        for raw in store["messages"].get(cid, []):
            if raw.get("entry") != "message":
                continue
            order += 1
            author = member_of(raw.get("author_id"))
            if from_user and from_user not in author["name"].lower() and from_user not in author.get("handle", "").lower():
                continue
            attachments = []
            if raw.get("media"):
                attachments.append({"name": f"{len(raw['media'])} media items", "kind": "image"})
            if raw.get("embed") and not raw["embed"].get("dismissed"):
                attachments.append({"name": raw["embed"].get("title", "Embed"), "kind": "link"})
            if raw.get("audio"):
                attachments.append({"name": raw["audio"].get("label", "Voice clip"), "kind": "audio"})
            if has_file and not attachments:
                continue
            body = raw.get("body") or ""
            haystack = (body + " " + author["name"] + " " + ch["name"]).lower()
            if q_low and q_low not in haystack:
                continue
            thread_replies = len((raw.get("thread") or {}).get("replies", []))
            results.append({
                "id": f"{cid}:{raw['id']}",
                "channel_id": cid,
                "workspace_id": ch.get("workspace_id", "hq"),
                "message_id": raw["id"],
                "channel": ch["name"] if ch.get("is_dm") else f"#{ch['name']}",
                "channel_kind": ch.get("kind", "public"),
                "date": "Today",
                "author": author["name"],
                "color": author.get("avatar_color"),
                "time": raw.get("time", ""),
                "snippet": body,
                "highlight": query if query else None,
                "attachments": attachments,
                "reactions": [{"emoji": r["emoji"], "count": r.get("count", 1)} for r in raw.get("reactions", [])],
                "replies": thread_replies,
                "_order": order,
                "_score": (2 if q_low and q_low in body.lower() else 1) + len(attachments),
            })

    if sort == "oldest":
        results.sort(key=lambda r: r["_order"])
    elif sort == "relevant":
        results.sort(key=lambda r: (-r["_score"], -r["_order"]))
    else:
        results.sort(key=lambda r: -r["_order"])

    for r in results:
        r.pop("_order", None)
        r.pop("_score", None)

    return {
        "query": query,
        "tokens": tokens,
        "sort": sort,
        "results": results[:30],
        "total": len(results),
    }


def build_member_groups():
    groups_map = {}
    order = ["Online", "Design", "Engineering", "Offline"]
    for m in store["members"].values():
        g = m.get("group") or ("Offline" if m.get("status") in ("offline", "invisible") else "Online")
        groups_map.setdefault(g, []).append(m)
    groups = []
    for title in order:
        if title in groups_map:
            groups.append({"id": title.lower(), "title": title, "members": groups_map.pop(title)})
    for title, items in groups_map.items():
        groups.append({"id": title.lower(), "title": title, "members": items})
    return groups


def build_voice_channels(wid):
    huddle = store.get("huddle") or {}
    self_member = member_of("alex")
    out = []
    for vc in store.get("voice_channels", []):
        if vc.get("workspace_id") != wid:
            continue
        participants = []
        for p in vc.get("participants", []):
            m = member_of(p["id"])
            is_self = p["id"] == "alex"
            participants.append({
                "id": p["id"],
                "name": m["name"],
                "color": m.get("avatar_color"),
                "speaking": bool(p.get("speaking")) and not (self_member.get("muted") if is_self else p.get("muted")),
                "muted": bool(self_member.get("muted")) if is_self else bool(p.get("muted")),
                "deafened": bool(self_member.get("deafened")) if is_self else bool(p.get("deafened")),
                "streaming": bool(huddle.get("sharing")) if is_self else bool(p.get("streaming")),
                "video": bool(huddle.get("camera_on")) if is_self else bool(p.get("video")),
                "hand_raised": bool(huddle.get("hand_raised")) if is_self else bool(p.get("hand_raised")),
                "presenting": bool(huddle.get("sharing")) if is_self else bool(p.get("presenting")),
                "is_self": is_self,
            })
        out.append({
            "id": vc["id"],
            "name": vc["name"],
            "capacity": vc.get("capacity", 8),
            "locked": bool(vc.get("locked")),
            "connected": bool(huddle.get("connected")) and huddle.get("channel_id") == vc["id"],
            "participants": participants,
        })
    return out


def build_huddle():
    h = store.get("huddle")
    if not isinstance(h, dict) or not h.get("connected"):
        return {"connected": False}
    self_member = member_of("alex")
    vc = next((v for v in store.get("voice_channels", []) if v["id"] == h.get("channel_id")), None)
    participants = []
    if vc:
        for p in vc.get("participants", []):
            m = member_of(p["id"])
            is_self = p["id"] == "alex"
            participants.append({
                "id": p["id"],
                "name": m["name"],
                "color": m.get("avatar_color"),
                "subtitle": m.get("title"),
                "speaking": bool(p.get("speaking")) and not (self_member.get("muted") if is_self else p.get("muted")),
                "muted": bool(self_member.get("muted")) if is_self else bool(p.get("muted")),
                "hand_raised": bool(h.get("hand_raised")) if is_self else bool(p.get("hand_raised")),
                "presenting": bool(h.get("sharing")) if is_self else bool(p.get("presenting")),
                "is_self": is_self,
            })
    chat = []
    for msg in h.get("chat", []):
        m = member_of(msg.get("author_id"))
        chat.append({
            "id": msg["id"],
            "author": m["name"],
            "author_id": msg.get("author_id"),
            "color": m.get("avatar_color"),
            "time": msg.get("time", ""),
            "body": msg.get("body", ""),
        })
    return {
        "connected": True,
        "channel_id": h.get("channel_id"),
        "channel_name": h.get("channel_name", "Design Lounge"),
        "status": h.get("status", "connected"),
        "quality": h.get("quality", "good"),
        "latency": h.get("latency", 24),
        "duration": fmt_duration(h.get("elapsed_seconds", 0)),
        "layout": h.get("layout", "spotlight"),
        "pinned": h.get("pinned"),
        "muted": bool(self_member.get("muted")),
        "deafened": bool(self_member.get("deafened")),
        "camera_on": bool(h.get("camera_on")),
        "sharing": bool(h.get("sharing")),
        "hand_raised": bool(h.get("hand_raised")),
        "participants": participants,
        "chat": chat,
        "chat_unread": int(h.get("chat_unread", 0)),
    }


def out():
    wid = store.get("workspace_id", "hq")
    cid = active_channel_id()
    ch = store["channels"][cid]
    raw_msgs = store["messages"].get(cid, [])
    msgs = [enrich_message(m) for m in raw_msgs]

    pinned = []
    for m in msgs:
        if m.get("entry") == "message" and m.get("pinned"):
            pinned.append({
                "id": m["id"],
                "author": m["author"],
                "color": m.get("avatar_color"),
                "time": m.get("time", ""),
                "body": m.get("body", ""),
            })

    channels_list = []
    dms_list = []
    browser_list = []
    for item in store["channels"].values():
        if item.get("workspace_id") != wid:
            continue
        if item.get("is_dm"):
            dm = dict(item)
            if item.get("member_id"):
                m = member_of(item["member_id"])
                dm["presence"] = m.get("status", "offline")
                dm["status_emoji"] = m.get("emoji")
                dm["status_text"] = m.get("status_text")
                dm["color"] = m.get("avatar_color")
            elif item.get("dm_members"):
                dm["members"] = [
                    {"name": member_of(mid)["name"], "color": member_of(mid).get("avatar_color")}
                    for mid in item["dm_members"]
                ]
            dms_list.append(dm)
        else:
            browser_list.append({
                "id": item["id"],
                "name": item["name"],
                "kind": item.get("kind", "public"),
                "topic": item.get("topic", ""),
                "members": item.get("member_count", 12),
                "joined": bool(item.get("joined")),
                "activity": item.get("activity", "Active"),
                "tags": item.get("tags", []),
            })
            if item.get("joined"):
                channels_list.append(item)

    # Enrich active channel metadata
    active_ch = dict(ch)
    if active_ch.get("is_dm") and active_ch.get("member_id"):
        m = member_of(active_ch["member_id"])
        active_ch["presence"] = m.get("status", "offline")
        active_ch["status_emoji"] = m.get("emoji")
        active_ch["color"] = m.get("avatar_color")

    # Active thread
    thread_data = None
    tid = store.get("thread_id")
    if tid:
        parent = find_message(cid, tid)
        if parent:
            ep = enrich_message(parent)
            replies = []
            for rep in (parent.get("thread") or {}).get("replies", []):
                rm = member_of(rep.get("author_id"))
                replies.append({
                    "id": rep["id"],
                    "author_id": rep.get("author_id"),
                    "author": rm["name"],
                    "avatar_color": rm.get("avatar_color"),
                    "color": rm.get("color"),
                    "badge": rm.get("badge"),
                    "badge_tone": rm.get("badge_tone"),
                    "time": rep.get("time", ""),
                    "body": rep.get("body", ""),
                    "reactions": rep.get("reactions", []),
                })
            thread_data = {
                "id": tid,
                "channel": active_ch["name"],
                "parent": ep,
                "replies": replies,
                "also_send": bool(store.get("also_send")),
            }

    # Activity feed enriched with actor names/colors
    act_out = []
    act_unread = 0
    for a in store.get("activity", []):
        actor = member_of(a.get("actor_id"))
        if a.get("unread"):
            act_unread += 1
        row = dict(a)
        row["actor"] = actor["name"]
        row["color"] = actor.get("avatar_color")
        act_out.append(row)

    profile = member_of(store["profile_id"]) if store.get("profile_id") else None
    typing_list = store.get("typing", {}).get(cid, [])

    return {
        "available": True,
        "demo_mode": bool(store.get("demo_mode", True)),
        "view": store.get("view", "feed"),
        "drawer": store.get("drawer"),
        "workspace_id": wid,
        "workspace": workspace_of(wid),
        "workspaces": store.get("workspaces", []),
        "folders": store.get("folders", []),
        "channel_id": cid,
        "channel": active_ch,
        "channels": channels_list,
        "voice_channels": build_voice_channels(wid),
        "dms": dms_list,
        "messages": msgs,
        "typing": typing_list,
        "typing_phase": typing_phase,
        "thread": thread_data,
        "pinned": pinned,
        "files": active_ch.get("files", []),
        "members": list(store["members"].values()),
        "member_groups": build_member_groups(),
        "profile_id": store.get("profile_id"),
        "profile": profile,
        "picker_mode": store.get("picker_mode"),
        "self": member_of("alex"),
        "huddle": build_huddle(),
        "activity": act_out,
        "activity_unread": act_unread,
        "browser_channels": browser_list,
        "search": build_search(),
        "toast": store.get("toast"),
        "events_triggered": int(store.get("events_triggered", 0)),
    }


def open_channel(cid, wid=None):
    if cid not in store["channels"]:
        return
    ch = store["channels"][cid]
    store["workspace_id"] = wid or ch.get("workspace_id", store.get("workspace_id", "hq"))
    store["channel_id"] = cid
    store["view"] = "feed"
    ch["unread"] = False
    ch["mentions"] = 0
    # Keep thread drawer synced if this channel has a threaded message
    if store.get("drawer") == "thread":
        first_thread = next(
            (m["id"] for m in store["messages"].get(cid, []) if m.get("thread")),
            None,
        )
        store["thread_id"] = first_thread
        if first_thread is None:
            store["drawer"] = None


def toggle_reaction_list(reactions, emoji):
    for r in reactions:
        if r["emoji"] == emoji:
            if r.get("mine"):
                r["count"] = max(0, int(r.get("count", 1)) - 1)
                r["mine"] = False
            else:
                r["count"] = int(r.get("count", 0)) + 1
                r["mine"] = True
            reactions[:] = [x for x in reactions if int(x.get("count", 0)) > 0]
            return
    reactions.append({"emoji": emoji, "count": 1, "mine": True, "tooltip": "You"})


def schedule_demo_reply(channel_id, thread_id=None, author_id=None, body=None, mention=False):
    global pending_reply, reply_cursor
    if not store.get("demo_mode"):
        return
    if author_id is None or body is None:
        author_id, body = SCRIPTED_REPLIES[reply_cursor % len(SCRIPTED_REPLIES)]
        reply_cursor += 1
    author = member_of(author_id)
    store.setdefault("typing", {})[channel_id] = [author["name"]]
    pending_reply = {
        "channel_id": channel_id,
        "thread_id": thread_id,
        "author_id": author_id,
        "body": body,
        "mention": mention,
        "due": time.time() + 1.4,
    }


def handle(msg):
    global pending_reply, sim_cursor
    cmd = msg.get("cmd")
    if not isinstance(cmd, str):
        return False

    if cmd == "set_demo_mode":
        store["demo_mode"] = bool(msg.get("enabled"))
        if store["demo_mode"]:
            set_toast("Demo Mode enabled — instant scripted workspace active")
        else:
            pending_reply = None
            store["typing"] = {}
            set_toast("Demo Mode paused — ready for a real chat provider", "muted")

    elif cmd == "reset_demo":
        pending_reply = None
        fresh = make_seed()
        store.clear()
        store.update(fresh)
        set_toast("Demo workspace reset to initial seed state")

    elif cmd == "set_view":
        view = msg.get("view", "feed")
        if view in ("feed", "stage", "activity", "browser", "search"):
            store["view"] = view
            if view == "stage":
                h = store.setdefault("huddle", {})
                if not h.get("connected"):
                    handle({"cmd": "join_voice", "channel_id": "design-lounge"})

    elif cmd == "showcase":
        preset = msg.get("preset")
        store["demo_mode"] = True
        if preset == "rich-feed":
            open_channel("product-launch", "hq")
            store["drawer"] = "thread"
            store["thread_id"] = "m3"
        elif preset == "media-people":
            open_channel("design-systems", "hq")
            store["drawer"] = "members"
        elif preset == "call-stage":
            store["workspace_id"] = "hq"
            handle({"cmd": "join_voice", "channel_id": "design-lounge"})
            store["view"] = "stage"
            store["drawer"] = None
        elif preset == "activity":
            store["view"] = "activity"
            store["drawer"] = None
        elif preset == "browser":
            store["view"] = "browser"
            store["drawer"] = None
        elif preset == "search":
            store["view"] = "search"
            store["search"]["query"] = "launch"
            store["drawer"] = None

    elif cmd == "sim_message":
        store["demo_mode"] = True
        cid = active_channel_id()
        author_id, body = SIM_MESSAGES[sim_cursor % len(SIM_MESSAGES)]
        sim_cursor += 1
        store["events_triggered"] = int(store.get("events_triggered", 0)) + 1
        schedule_demo_reply(cid, author_id=author_id, body=body)
        set_toast(f"{member_of(author_id)['name']} started typing in #{store['channels'][cid]['name']}…")

    elif cmd == "sim_mention":
        store["demo_mode"] = True
        cid = "product-launch"
        mid = next_id("m")
        store["events_triggered"] = int(store.get("events_triggered", 0)) + 1
        store["messages"].setdefault(cid, []).append({
            "id": mid,
            "entry": "message",
            "author_id": "maya",
            "time": now_label(),
            "short_time": now_label(),
            "mentioned": True,
            "body": "Quick ping — can you sign off on the final Chorus demo build?",
            "mentions": [{"kind": "user", "label": "alex-rivera", "highlight": True, "member_id": "alex"}],
            "reactions": [{"emoji": "👀", "count": 1, "mine": False}],
        })
        if store.get("channel_id") != cid or store.get("view") != "feed":
            store["channels"][cid]["unread"] = True
            store["channels"][cid]["mentions"] = int(store["channels"][cid].get("mentions", 0)) + 1
        store["activity"].insert(0, {
            "id": next_id("act"),
            "kind": "mention",
            "actor_id": "maya",
            "channel_id": cid,
            "workspace_id": "hq",
            "channel": "#product-launch",
            "action": "mentioned you",
            "snippet": "@alex-rivera Quick ping — can you sign off on the final Chorus demo build?",
            "time": "Just now",
            "unread": True,
            "message_id": mid,
        })
        set_toast("Maya Chen mentioned you in #product-launch")

    elif cmd == "sim_huddle":
        store["demo_mode"] = True
        store["events_triggered"] = int(store.get("events_triggered", 0)) + 1
        handle({"cmd": "join_voice", "channel_id": "design-lounge"})
        store["view"] = "stage"
        set_toast("Joined Design Lounge huddle · 5 participants active")

    elif cmd == "dismiss_toast":
        store["toast"] = None

    elif cmd == "select_workspace":
        wid = msg.get("workspace_id")
        if wid:
            store["workspace_id"] = wid
            for ws in store.get("workspaces", []):
                if ws["id"] == wid:
                    ws["unread"] = False
                    ws["mentions"] = 0
            for f in store.get("folders", []):
                for ws in f.get("items", []):
                    if ws["id"] == wid:
                        ws["unread"] = False
                        ws["mentions"] = 0
            # Open first joined channel in that workspace
            first = next(
                (c["id"] for c in store["channels"].values() if c.get("workspace_id") == wid and c.get("joined") and not c.get("is_dm")),
                None,
            )
            if first:
                open_channel(first, wid)

    elif cmd == "toggle_folder":
        fid = msg.get("folder_id")
        for f in store.get("folders", []):
            if f["id"] == fid:
                f["collapsed"] = not f.get("collapsed", False)

    elif cmd == "add_workspace":
        wid = next_id("ws")
        idx = len(store.get("workspaces", [])) + 1
        name = f"Team Space {idx}"
        store["workspaces"].append({
            "id": wid,
            "name": name,
            "initial": f"T{idx}",
            "color": "#d9649a",
            "unread": False,
            "mentions": 0,
        })
        cid = f"{wid}-general"
        store["channels"][cid] = {
            "id": cid,
            "workspace_id": wid,
            "name": "general",
            "kind": "public",
            "topic": f"Welcome to {name}",
            "description": "Newly created demo workspace channel.",
            "starred": False,
            "unread": False,
            "muted": False,
            "mentions": 0,
            "notifications": "all",
            "joined": True,
            "creator": "Alex Rivera",
            "created": "Today",
            "member_count": 4,
            "tags": ["new"],
            "activity": "Just now",
            "files": [],
        }
        store["messages"][cid] = [
            {
                "id": next_id("sys"),
                "entry": "system",
                "kind": "join",
                "time": now_label(),
                "parts": [
                    {"text": "Alex Rivera", "strong": True},
                    {"text": f"created workspace {name}", "muted": True},
                ],
            }
        ]
        open_channel(cid, wid)
        set_toast(f"Created workspace {name}")

    elif cmd == "open_channel":
        open_channel(msg.get("channel_id"), msg.get("workspace_id"))

    elif cmd == "toggle_star":
        cid = msg.get("channel_id") or active_channel_id()
        if cid in store["channels"]:
            store["channels"][cid]["starred"] = not store["channels"][cid].get("starred", False)

    elif cmd == "update_topic":
        cid = msg.get("channel_id") or active_channel_id()
        if cid in store["channels"] and isinstance(msg.get("topic"), str):
            store["channels"][cid]["topic"] = msg["topic"].strip()

    elif cmd == "update_description":
        cid = msg.get("channel_id") or active_channel_id()
        if cid in store["channels"] and isinstance(msg.get("description"), str):
            store["channels"][cid]["description"] = msg["description"].strip()

    elif cmd == "set_notifications":
        cid = msg.get("channel_id") or active_channel_id()
        level = msg.get("level")
        if cid in store["channels"] and level in ("all", "mentions", "muted"):
            store["channels"][cid]["notifications"] = level
            store["channels"][cid]["muted"] = level == "muted"

    elif cmd == "join_channel":
        cid = msg.get("channel_id")
        if cid in store["channels"]:
            store["channels"][cid]["joined"] = True
            store["channels"][cid]["member_count"] = int(store["channels"][cid].get("member_count", 10)) + 1
            open_channel(cid)
            set_toast(f"Joined #{store['channels'][cid]['name']}")

    elif cmd == "leave_channel":
        cid = msg.get("channel_id") or active_channel_id()
        if cid in store["channels"] and not store["channels"][cid].get("is_dm"):
            store["channels"][cid]["joined"] = False
            set_toast(f"Left #{store['channels'][cid]['name']}", "muted")
            if store.get("channel_id") == cid:
                fallback = next(
                    (c["id"] for c in store["channels"].values() if c.get("workspace_id") == store["workspace_id"] and c.get("joined") and not c.get("is_dm")),
                    None,
                )
                if fallback:
                    store["channel_id"] = fallback

    elif cmd == "close_dm":
        cid = msg.get("channel_id")
        if cid in store["channels"] and store["channels"][cid].get("is_dm"):
            store["channels"].pop(cid, None)
            if store.get("channel_id") == cid:
                open_channel("product-launch", "hq")

    elif cmd == "set_drawer":
        wanted = msg.get("drawer")
        if wanted == store.get("drawer") and not msg.get("force"):
            store["drawer"] = None
        else:
            store["drawer"] = wanted
            if wanted == "thread" and msg.get("thread_id"):
                store["thread_id"] = msg["thread_id"]
            elif wanted == "thread" and not store.get("thread_id"):
                cid = active_channel_id()
                store["thread_id"] = next(
                    (m["id"] for m in store["messages"].get(cid, []) if m.get("entry") == "message"),
                    None,
                )

    elif cmd == "open_thread":
        cid = msg.get("channel_id") or active_channel_id()
        if cid != store.get("channel_id"):
            open_channel(cid)
        store["thread_id"] = msg.get("message_id")
        store["drawer"] = "thread"
        m = find_message(cid, store["thread_id"])
        if m and isinstance(m.get("thread"), dict):
            m["thread"]["unread"] = False

    elif cmd == "send_message":
        text = (msg.get("text") or "").strip()
        attachments = msg.get("attachments") or []
        if not text and not attachments:
            return False
        cid = msg.get("channel_id") or active_channel_id()
        mid = next_id("m")
        entry = {
            "id": mid,
            "entry": "message",
            "author_id": "alex",
            "time": now_label(),
            "short_time": now_label(),
            "body": text,
            "reactions": [],
        }
        if isinstance(msg.get("reply_to"), dict):
            entry["reply_to"] = msg["reply_to"]
        if attachments:
            for att in attachments:
                store["channels"][cid].setdefault("files", []).insert(0, {
                    "id": next_id("f"),
                    "name": att.get("name", "attachment"),
                    "detail": att.get("detail", "Shared just now · Alex Rivera"),
                    "kind": "doc",
                })
        # Support quick /poll slash command in Demo Mode!
        if text.startswith("/poll"):
            q = text[5:].strip() or "Quick team check-in?"
            entry["body"] = "Started a new poll:"
            entry["poll"] = {
                "question": q,
                "multiple": False,
                "anonymous": False,
                "closed": False,
                "show_results": True,
                "remaining": "Closes in 24h",
                "options": [
                    {"id": next_id("o"), "label": "Yes — ship it", "votes": 1, "voted": True, "voters": ["Alex Rivera"]},
                    {"id": next_id("o"), "label": "Needs one more pass", "votes": 0, "voted": False, "voters": []},
                ],
            }
        elif text.startswith("/shrug"):
            entry["body"] = (text[6:].strip() + " ¯\\_(ツ)_/¯").strip()
        store["messages"].setdefault(cid, []).append(entry)
        if store["channels"][cid].get("is_dm"):
            store["channels"][cid]["preview"] = f"You: {entry['body'][:42]}"
            store["channels"][cid]["time"] = "now"
        schedule_demo_reply(cid)

    elif cmd == "edit_message":
        cid = msg.get("channel_id") or active_channel_id()
        m = find_message(cid, msg.get("message_id"))
        text = (msg.get("text") or "").strip()
        if m and text:
            m["body"] = text
            m["edited"] = f"Edited at {now_label()}"

    elif cmd == "delete_message":
        cid = msg.get("channel_id") or active_channel_id()
        mid = msg.get("message_id")
        store["messages"][cid] = [x for x in store["messages"].get(cid, []) if x.get("id") != mid]
        if store.get("thread_id") == mid:
            store["thread_id"] = None
            if store.get("drawer") == "thread":
                store["drawer"] = None

    elif cmd == "toggle_reaction":
        cid = msg.get("channel_id") or active_channel_id()
        emoji = msg.get("emoji")
        if not emoji:
            return False
        m = find_message(cid, msg.get("message_id"))
        if m:
            if msg.get("reply_id"):
                for rep in (m.get("thread") or {}).get("replies", []):
                    if rep["id"] == msg["reply_id"]:
                        toggle_reaction_list(rep.setdefault("reactions", []), emoji)
                        break
            else:
                toggle_reaction_list(m.setdefault("reactions", []), emoji)

    elif cmd == "toggle_pin":
        cid = msg.get("channel_id") or active_channel_id()
        m = find_message(cid, msg.get("message_id"))
        if m:
            m["pinned"] = False if m.get("pinned") else "Pinned by Alex Rivera"

    elif cmd == "toggle_bookmark":
        cid = msg.get("channel_id") or active_channel_id()
        m = find_message(cid, msg.get("message_id"))
        if m:
            m["bookmarked"] = not bool(m.get("bookmarked"))

    elif cmd == "send_thread_reply":
        cid = msg.get("channel_id") or active_channel_id()
        tid = msg.get("thread_id") or store.get("thread_id")
        text = (msg.get("text") or "").strip()
        m = find_message(cid, tid)
        if not m or not text:
            return False
        thread = m.setdefault("thread", {"unread": False, "last_reply": "just now", "replies": []})
        thread["replies"].append({
            "id": next_id("t"),
            "author_id": "alex",
            "time": now_label(),
            "body": text,
            "reactions": [],
        })
        thread["last_reply"] = "just now"
        if store.get("also_send"):
            store["messages"].setdefault(cid, []).append({
                "id": next_id("m"),
                "entry": "message",
                "author_id": "alex",
                "time": now_label(),
                "short_time": now_label(),
                "body": text,
                "reply_to": {"author": member_of(m.get("author_id"))["name"], "text": (m.get("body") or "")[:64]},
                "reactions": [],
            })
        schedule_demo_reply(cid, thread_id=tid)

    elif cmd == "toggle_also_send":
        store["also_send"] = not bool(store.get("also_send"))

    elif cmd == "vote_poll":
        cid = msg.get("channel_id") or active_channel_id()
        m = find_message(cid, msg.get("message_id"))
        opt_id = msg.get("option_id")
        poll = m.get("poll") if m else None
        if poll and not poll.get("closed"):
            multi = bool(poll.get("multiple"))
            for opt in poll.get("options", []):
                if opt["id"] == opt_id:
                    if opt.get("voted"):
                        opt["voted"] = False
                        opt["votes"] = max(0, int(opt.get("votes", 1)) - 1)
                        opt["voters"] = [v for v in opt.get("voters", []) if v != "Alex Rivera"]
                    else:
                        opt["voted"] = True
                        opt["votes"] = int(opt.get("votes", 0)) + 1
                        opt.setdefault("voters", []).insert(0, "Alex Rivera")
                elif not multi and opt.get("voted"):
                    opt["voted"] = False
                    opt["votes"] = max(0, int(opt.get("votes", 1)) - 1)
                    opt["voters"] = [v for v in opt.get("voters", []) if v != "Alex Rivera"]

    elif cmd == "end_poll":
        cid = msg.get("channel_id") or active_channel_id()
        m = find_message(cid, msg.get("message_id"))
        if m and m.get("poll"):
            m["poll"]["closed"] = True
            m["poll"]["remaining"] = "Poll closed"

    elif cmd == "audio_toggle":
        cid = msg.get("channel_id") or active_channel_id()
        m = find_message(cid, msg.get("message_id"))
        if m and m.get("audio"):
            a = m["audio"]
            a["playing"] = not bool(a.get("playing"))
            if a["playing"] and a.get("progress", 0) >= 0.99:
                a["progress"] = 0.0
                a["elapsed"] = 0

    elif cmd == "audio_seek":
        cid = msg.get("channel_id") or active_channel_id()
        m = find_message(cid, msg.get("message_id"))
        ratio = msg.get("progress")
        if m and m.get("audio") and isinstance(ratio, (int, float)):
            clamped = max(0.0, min(1.0, float(ratio)))
            m["audio"]["progress"] = clamped
            m["audio"]["elapsed"] = round(clamped * float(m["audio"].get("duration", 42)), 1)

    elif cmd == "audio_speed":
        cid = msg.get("channel_id") or active_channel_id()
        m = find_message(cid, msg.get("message_id"))
        if m and m.get("audio"):
            speeds = [1.0, 1.5, 2.0]
            cur = float(m["audio"].get("speed", 1.0))
            nxt = speeds[(speeds.index(cur) + 1) % len(speeds)] if cur in speeds else 1.5
            m["audio"]["speed"] = nxt

    elif cmd == "audio_transcript":
        cid = msg.get("channel_id") or active_channel_id()
        m = find_message(cid, msg.get("message_id"))
        if m and m.get("audio"):
            m["audio"]["transcript_open"] = not bool(m["audio"].get("transcript_open"))

    elif cmd == "reveal_media":
        cid = msg.get("channel_id") or active_channel_id()
        m = find_message(cid, msg.get("message_id"))
        idx = msg.get("index")
        if m and isinstance(m.get("media"), list) and isinstance(idx, int) and 1 <= idx <= len(m["media"]):
            item = m["media"][idx - 1]
            item["revealed"] = not bool(item.get("revealed"))

    elif cmd == "dismiss_embed":
        cid = msg.get("channel_id") or active_channel_id()
        m = find_message(cid, msg.get("message_id"))
        if m and m.get("embed"):
            m["embed"]["dismissed"] = True

    elif cmd == "update_self_status":
        me = store["members"]["alex"]
        if isinstance(msg.get("status"), str):
            me["status"] = msg["status"]
        if "emoji" in msg:
            me["emoji"] = msg["emoji"]
        if "text" in msg:
            me["status_text"] = msg["text"]
        if "expires" in msg:
            me["expires"] = msg["expires"]

    elif cmd == "toggle_self_mute":
        me = store["members"]["alex"]
        me["muted"] = not bool(me.get("muted"))

    elif cmd == "toggle_self_deafen":
        me = store["members"]["alex"]
        me["deafened"] = not bool(me.get("deafened"))
        if me["deafened"]:
            me["muted"] = True

    elif cmd == "open_profile":
        store["profile_id"] = msg.get("member_id") or msg.get("participant")

    elif cmd == "close_profile":
        store["profile_id"] = None

    elif cmd == "quick_dm":
        mid = msg.get("member_id")
        text = (msg.get("text") or "").strip()
        if not mid or mid not in store["members"]:
            return False
        store["profile_id"] = None
        dm_id = f"dm-{mid}"
        if dm_id not in store["channels"]:
            m = member_of(mid)
            store["channels"][dm_id] = {
                "id": dm_id,
                "workspace_id": store.get("workspace_id", "hq"),
                "name": m["name"],
                "kind": "dm",
                "is_dm": True,
                "member_id": mid,
                "topic": f"Direct message with {m['name']}",
                "description": "1-on-1 direct message.",
                "unread": False,
                "muted": False,
                "mentions": 0,
                "preview": "",
                "time": "now",
                "joined": True,
                "member_count": 2,
                "files": [],
            }
            store["messages"].setdefault(dm_id, [])
        open_channel(dm_id)
        if text:
            handle({"cmd": "send_message", "channel_id": dm_id, "text": text})

    elif cmd == "open_picker":
        store["picker_mode"] = msg.get("mode", "new-dm")

    elif cmd == "close_picker":
        store["picker_mode"] = None

    elif cmd == "confirm_picker":
        mode = store.get("picker_mode")
        ids = [i for i in (msg.get("member_ids") or []) if i in store["members"] and i != "alex"]
        store["picker_mode"] = None
        if not ids:
            return True
        if mode == "new-dm":
            if len(ids) == 1:
                handle({"cmd": "quick_dm", "member_id": ids[0]})
            else:
                dm_id = next_id("dm-")
                names = [member_of(i)["name"].split()[0] for i in ids]
                title = ", ".join(names[:3]) + (f" +{len(names) - 3}" if len(names) > 3 else "")
                store["channels"][dm_id] = {
                    "id": dm_id,
                    "workspace_id": store.get("workspace_id", "hq"),
                    "name": title,
                    "kind": "dm",
                    "is_dm": True,
                    "dm_members": ids + ["alex"],
                    "topic": ", ".join(member_of(i)["name"] for i in ids + ["alex"]),
                    "description": "Group direct message.",
                    "unread": False,
                    "muted": False,
                    "mentions": 0,
                    "preview": "Group DM started",
                    "time": "now",
                    "joined": True,
                    "member_count": len(ids) + 1,
                    "files": [],
                }
                store["messages"][dm_id] = [
                    {
                        "id": next_id("sys"),
                        "entry": "system",
                        "kind": "join",
                        "time": now_label(),
                        "parts": [
                            {"text": "Alex Rivera", "strong": True},
                            {"text": f"started a group DM with {title}", "muted": True},
                        ],
                    }
                ]
                open_channel(dm_id)
                set_toast(f"Created group DM with {title}")
        else:
            names = ", ".join(member_of(i)["name"] for i in ids)
            set_toast(f"Invited {names}")

    elif cmd == "join_voice":
        vc_id = msg.get("channel_id") or "design-lounge"
        vc = next((v for v in store.get("voice_channels", []) if v["id"] == vc_id), None)
        if vc:
            # Remove self from other voice channels
            for other in store.get("voice_channels", []):
                other["participants"] = [p for p in other.get("participants", []) if p["id"] != "alex"]
            vc["participants"].append({
                "id": "alex",
                "speaking": False,
                "muted": bool(member_of("alex").get("muted")),
                "deafened": bool(member_of("alex").get("deafened")),
                "streaming": False,
                "video": False,
                "hand_raised": False,
                "is_self": True,
            })
            h = store.setdefault("huddle", {})
            h["connected"] = True
            h["channel_id"] = vc["id"]
            h["channel_name"] = vc["name"]
            h["status"] = "connected"
            if msg.get("open_stage"):
                store["view"] = "stage"

    elif cmd == "leave_voice":
        for other in store.get("voice_channels", []):
            other["participants"] = [p for p in other.get("participants", []) if p["id"] != "alex"]
        store["huddle"]["connected"] = False
        if store.get("view") == "stage":
            store["view"] = "feed"
        set_toast("Disconnected from voice channel", "muted")

    elif cmd == "huddle_toggle":
        field = msg.get("field")
        h = store.get("huddle")
        if h and field in ("camera_on", "sharing", "hand_raised"):
            h[field] = not bool(h.get(field))
            if field == "sharing" and h[field]:
                h["layout"] = "spotlight"
                h["pinned"] = "alex"

    elif cmd == "huddle_layout":
        layout = msg.get("layout")
        if layout in ("grid", "spotlight"):
            store["huddle"]["layout"] = layout

    elif cmd == "huddle_pin":
        pid = msg.get("participant")
        if msg.get("pinned"):
            store["huddle"]["pinned"] = pid
            store["huddle"]["layout"] = "spotlight"
        else:
            store["huddle"]["pinned"] = None

    elif cmd == "huddle_chat":
        text = (msg.get("text") or "").strip()
        if text:
            store["huddle"].setdefault("chat", []).append({
                "id": next_id("hc"),
                "author_id": "alex",
                "time": now_label(),
                "body": text,
            })
            store["huddle"]["chat_unread"] = 0

    elif cmd == "activity_read":
        aid = msg.get("id")
        for a in store.get("activity", []):
            if a["id"] == aid:
                a["unread"] = not bool(a.get("unread"))
                break

    elif cmd == "activity_read_all":
        for a in store.get("activity", []):
            a["unread"] = False

    elif cmd == "activity_dismiss":
        aid = msg.get("id")
        store["activity"] = [a for a in store.get("activity", []) if a["id"] != aid]

    elif cmd == "activity_jump":
        aid = msg.get("id")
        item = next((a for a in store.get("activity", []) if a["id"] == aid), None)
        if item:
            item["unread"] = False
            if item.get("open_stage"):
                handle({"cmd": "join_voice", "channel_id": "design-lounge", "open_stage": True})
            else:
                open_channel(item.get("channel_id"), item.get("workspace_id"))
                if item.get("open_thread") and item.get("message_id"):
                    store["thread_id"] = item["message_id"]
                    store["drawer"] = "thread"

    elif cmd == "search_update":
        s = store.setdefault("search", {"query": "", "tokens": [], "sort": "newest"})
        if "query" in msg and isinstance(msg["query"], str):
            s["query"] = msg["query"]
        if "sort" in msg and msg["sort"] in ("newest", "oldest", "relevant"):
            s["sort"] = msg["sort"]
        if msg.get("clear"):
            s["query"] = ""
            s["tokens"] = []

    elif cmd == "search_add_token":
        tok = msg.get("token")
        if isinstance(tok, dict) and tok.get("id"):
            tokens = store["search"].setdefault("tokens", [])
            if not any(t.get("id") == tok["id"] for t in tokens):
                tokens.append(tok)

    elif cmd == "search_remove_token":
        tid = msg.get("id")
        store["search"]["tokens"] = [t for t in store["search"].get("tokens", []) if t.get("id") != tid]

    elif cmd == "search_jump":
        rid = str(msg.get("id") or "")
        if ":" in rid:
            cid, _mid = rid.split(":", 1)
            open_channel(cid)

    else:
        return False

    save()
    return True


def step():
    global pending_reply, last_tick, typing_phase
    now = time.time()
    changed = False

    if store.get("toast") and toast_until and now >= toast_until:
        store["toast"] = None
        changed = True

    if pending_reply is not None:
        typing_phase = (typing_phase % 3) + 1
        changed = True
        if now >= pending_reply["due"]:
            cid = pending_reply["channel_id"]
            tid = pending_reply.get("thread_id")
            aid = pending_reply["author_id"]
            body = pending_reply["body"]
            store.get("typing", {}).pop(cid, None)
            if tid:
                parent = find_message(cid, tid)
                if parent:
                    thread = parent.setdefault("thread", {"unread": False, "last_reply": "just now", "replies": []})
                    thread["replies"].append({
                        "id": next_id("t"),
                        "author_id": aid,
                        "time": now_label(),
                        "body": body,
                        "reactions": [],
                    })
                    thread["last_reply"] = "just now"
            else:
                store["messages"].setdefault(cid, []).append({
                    "id": next_id("m"),
                    "entry": "message",
                    "author_id": aid,
                    "time": now_label(),
                    "short_time": now_label(),
                    "body": body,
                    "reactions": [{"emoji": "👍", "count": 1, "mine": False}],
                })
            pending_reply = None
            save()

    # Advance playing audio clips (1s) and huddle clock (1s on stage, 5s in background)
    dt = now - last_tick
    tick_interval = 1.0 if (store.get("view") == "stage" or any_audio_playing()) else 5.0
    if dt >= tick_interval:
        last_tick = now
        for msgs in store.get("messages", {}).values():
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

        h = store.get("huddle")
        if isinstance(h, dict) and h.get("connected") and store.get("demo_mode"):
            h["elapsed_seconds"] = int(h.get("elapsed_seconds", 0)) + max(1, int(round(dt)))
            # Gently rotate active speaker every 5 seconds in Demo Mode
            vc = next((v for v in store.get("voice_channels", []) if v["id"] == h.get("channel_id")), None)
            if vc:
                eligible = [p for p in vc.get("participants", []) if not p.get("muted") and p["id"] != "alex"]
                if eligible:
                    idx = (h["elapsed_seconds"] // 5) % len(eligible)
                    for i, p in enumerate(eligible):
                        p["speaking"] = (i == idx)
            changed = True

    return changed


def any_audio_playing():
    for msgs in store.get("messages", {}).values():
        for m in msgs:
            a = m.get("audio")
            if isinstance(a, dict) and a.get("playing"):
                return True
    return False


def has_active_timer():
    if pending_reply is not None or store.get("toast") or any_audio_playing():
        return True
    h = store.get("huddle")
    return isinstance(h, dict) and bool(h.get("connected")) and bool(store.get("demo_mode"))


def receive(line):
    try:
        value = json.loads(line.decode("utf-8"))
        encode(value).encode("utf-8")
    except ValueError:
        return
    msg = value.get("message") if isinstance(value, dict) else None
    if isinstance(msg, dict):
        handle(msg)


def main():
    load()
    last = ""
    buf = b""
    stdin = sys.stdin.fileno()
    while True:
        step()
        line = encode(out())
        if line != last:
            sys.stdout.buffer.write(line.encode("utf-8") + b"\n")
            sys.stdout.buffer.flush()
            last = line
        wait = 0.25 if pending_reply is not None else (1.0 if has_active_timer() else 30.0)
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
                receive(raw)


if __name__ == "__main__":
    main()
