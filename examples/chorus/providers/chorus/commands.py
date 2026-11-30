"""Command handlers mutating Chorus provider state."""

import time
from datetime import datetime

from seed import make_seed
from snapshot import active_channel_id, find_message, member_of

SIM_MESSAGES = [
    ("maya", "Just uploaded a fresh dark/light contrast pass — let me know how the indigo pills look!"),
    ("kenji", "Heads up: `providers/chorus` contract is frozen so we can plug in a real WebSocket transport next."),
    ("elena", "Quick reminder: we're doing a 10-minute demo walkthrough in Design Lounge shortly."),
    ("priya", "Updated the emoji reaction hover states so they feel snappier in compact mode."),
]


def now_label():
    return datetime.now().strftime("%-I:%M %p")


def next_id(store, prefix="m"):
    n = int(store.get("next_id", 100)) + 1
    store["next_id"] = n
    return f"{prefix}{n}"


def open_channel(store, cid, wid=None, focus_msg=None, focus_reply=None):
    if cid not in store["channels"]:
        return
    ch = store["channels"][cid]
    store["workspace_id"] = wid or ch.get("workspace_id", store.get("workspace_id", "hq"))
    store["channel_id"] = cid
    store["view"] = "feed"
    ch["unread"] = False
    ch["mentions"] = 0
    store["focused_message_id"] = focus_msg
    store["focused_reply_id"] = focus_reply
    if focus_msg:
        store["focus_seq"] = int(store.get("focus_seq", 0)) + 1
    if store.get("drawer") == "thread" and not focus_reply:
        first_thread = next((m["id"] for m in store["messages"].get(cid, []) if m.get("thread")), None)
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


def handle(store, msg, rt):
    cmd = msg.get("cmd")
    if not isinstance(cmd, str):
        return False

    if cmd == "set_demo_mode":
        store["demo_mode"] = bool(msg.get("enabled"))
        if store["demo_mode"]:
            rt.set_toast("Demo Mode enabled — instant scripted workspace active")
        else:
            rt.clear_pending_replies()
            rt.set_toast("Demo Mode paused — ready for a real chat provider", "muted")

    elif cmd == "reset_demo":
        rt.clear_pending_replies()
        fresh = make_seed()
        store.clear()
        store.update(fresh)
        rt.set_toast("Demo workspace reset to initial seed state")

    elif cmd == "set_view":
        view = msg.get("view", "feed")
        if view in ("feed", "stage", "activity", "browser", "search"):
            store["view"] = view
            if view == "stage" and not (store.get("huddle") or {}).get("connected"):
                handle(store, {"cmd": "join_voice", "channel_id": "design-lounge"}, rt)

    elif cmd == "clear_focus":
        store["focused_message_id"] = None
        store["focused_reply_id"] = None

    elif cmd == "showcase":
        preset = msg.get("preset")
        store["demo_mode"] = True
        if preset == "rich-feed":
            open_channel(store, "product-launch", "hq")
            store["drawer"] = "thread"
            store["thread_id"] = "m3"
        elif preset == "media-people":
            open_channel(store, "design-systems", "hq")
            store["drawer"] = "members"
        elif preset == "call-stage":
            store["workspace_id"] = "hq"
            handle(store, {"cmd": "join_voice", "channel_id": "design-lounge"}, rt)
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
        cid = active_channel_id(store)
        author_id, body = SIM_MESSAGES[rt.next_sim_index() % len(SIM_MESSAGES)]
        store["events_triggered"] = int(store.get("events_triggered", 0)) + 1
        rt.schedule_reply(cid, author_id=author_id, body=body)
        rt.set_toast(f"{member_of(store, author_id)['name']} started typing in #{store['channels'][cid]['name']}…")

    elif cmd == "sim_mention":
        store["demo_mode"] = True
        cid = "product-launch"
        mid = next_id(store, "m")
        store["events_triggered"] = int(store.get("events_triggered", 0)) + 1
        store["messages"].setdefault(cid, []).append({
            "id": mid,
            "entry": "message",
            "author_id": "maya",
            "ts": int(time.time()),
            "date": "Today",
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
            "id": next_id(store, "act"),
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
        rt.set_toast("Maya Chen mentioned you in #product-launch")

    elif cmd == "sim_huddle":
        store["demo_mode"] = True
        store["events_triggered"] = int(store.get("events_triggered", 0)) + 1
        handle(store, {"cmd": "join_voice", "channel_id": "design-lounge"}, rt)
        store["view"] = "stage"
        rt.set_toast("Joined Design Lounge huddle · 5 participants active")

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
            first = next(
                (c["id"] for c in store["channels"].values() if c.get("workspace_id") == wid and c.get("joined") and not c.get("is_dm")),
                None,
            )
            if first:
                open_channel(store, first, wid)

    elif cmd == "toggle_folder":
        fid = msg.get("folder_id")
        for f in store.get("folders", []):
            if f["id"] == fid:
                f["collapsed"] = not f.get("collapsed", False)

    elif cmd == "add_workspace":
        wid = next_id(store, "ws")
        idx = len(store.get("workspaces", [])) + 1
        name = f"Team Space {idx}"
        store["workspaces"].append({"id": wid, "name": name, "initial": f"T{idx}", "color": "#d9649a", "unread": False, "mentions": 0})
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
                "id": next_id(store, "sys"),
                "entry": "system",
                "kind": "join",
                "time": now_label(),
                "parts": [{"text": "Alex Rivera", "strong": True}, {"text": f"created workspace {name}", "muted": True}],
            }
        ]
        open_channel(store, cid, wid)
        rt.set_toast(f"Created workspace {name}")

    elif cmd == "open_channel":
        open_channel(store, msg.get("channel_id"), msg.get("workspace_id"))

    elif cmd == "toggle_star":
        cid = msg.get("channel_id") or active_channel_id(store)
        if cid in store["channels"]:
            store["channels"][cid]["starred"] = not store["channels"][cid].get("starred", False)

    elif cmd == "update_topic":
        cid = msg.get("channel_id") or active_channel_id(store)
        if cid in store["channels"] and isinstance(msg.get("topic"), str):
            store["channels"][cid]["topic"] = msg["topic"].strip()

    elif cmd == "update_description":
        cid = msg.get("channel_id") or active_channel_id(store)
        if cid in store["channels"] and isinstance(msg.get("description"), str):
            store["channels"][cid]["description"] = msg["description"].strip()

    elif cmd == "set_notifications":
        cid = msg.get("channel_id") or active_channel_id(store)
        level = msg.get("level")
        if cid in store["channels"] and level in ("all", "mentions", "muted"):
            store["channels"][cid]["notifications"] = level
            store["channels"][cid]["muted"] = level == "muted"

    elif cmd == "join_channel":
        cid = msg.get("channel_id")
        if cid in store["channels"]:
            store["channels"][cid]["joined"] = True
            store["channels"][cid]["member_count"] = int(store["channels"][cid].get("member_count", 10)) + 1
            open_channel(store, cid)
            rt.set_toast(f"Joined #{store['channels'][cid]['name']}")

    elif cmd == "leave_channel":
        cid = msg.get("channel_id") or active_channel_id(store)
        if cid in store["channels"] and not store["channels"][cid].get("is_dm"):
            store["channels"][cid]["joined"] = False
            rt.set_toast(f"Left #{store['channels'][cid]['name']}", "muted")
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
                open_channel(store, "product-launch", "hq")

    elif cmd == "set_drawer":
        wanted = msg.get("drawer")
        if wanted == store.get("drawer") and not msg.get("force"):
            store["drawer"] = None
        else:
            store["drawer"] = wanted
            if wanted == "thread" and msg.get("thread_id"):
                store["thread_id"] = msg["thread_id"]
            elif wanted == "thread" and not store.get("thread_id"):
                cid = active_channel_id(store)
                store["thread_id"] = next((m["id"] for m in store["messages"].get(cid, []) if m.get("entry") == "message"), None)

    elif cmd == "open_thread":
        cid = msg.get("channel_id") or active_channel_id(store)
        if cid != store.get("channel_id"):
            open_channel(store, cid)
        store["thread_id"] = msg.get("message_id")
        store["focused_reply_id"] = None
        store["drawer"] = "thread"
        m = find_message(store, cid, store["thread_id"])
        if m and isinstance(m.get("thread"), dict):
            m["thread"]["unread"] = False

    elif cmd == "send_message":
        text = (msg.get("text") or "").strip()
        raw_atts = [a for a in (msg.get("attachments") or []) if isinstance(a, dict) and a.get("name")]
        if not text and not raw_atts:
            return False
        cid = msg.get("channel_id") or active_channel_id(store)
        store["focused_message_id"] = None
        store["focused_reply_id"] = None
        mid = next_id(store, "m")
        saved_atts = [
            {"id": next_id(store, "f"), "name": a["name"], "detail": a.get("detail") or "Shared just now · Alex Rivera", "kind": a.get("kind", "doc")}
            for a in raw_atts
        ]
        entry = {
            "id": mid,
            "entry": "message",
            "author_id": "alex",
            "ts": int(time.time()),
            "date": "Today",
            "time": now_label(),
            "short_time": now_label(),
            "body": text,
            "reactions": [],
        }
        if saved_atts:
            entry["attachments"] = saved_atts
            for att in saved_atts:
                store["channels"][cid].setdefault("files", []).insert(0, att)
        if isinstance(msg.get("reply_to"), dict):
            entry["reply_to"] = msg["reply_to"]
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
                    {"id": next_id(store, "o"), "label": "Yes — ship it", "votes": 1, "voted": True, "voters": ["Alex Rivera"]},
                    {"id": next_id(store, "o"), "label": "Needs one more pass", "votes": 0, "voted": False, "voters": []},
                ],
            }
        elif text.startswith("/shrug"):
            entry["body"] = (text[6:].strip() + " ¯\\_(ツ)_/¯").strip()
        store["messages"].setdefault(cid, []).append(entry)
        if store["channels"][cid].get("is_dm"):
            preview = entry["body"] or f"Shared {saved_atts[0]['name']}"
            store["channels"][cid]["preview"] = f"You: {preview[:42]}"
            store["channels"][cid]["time"] = "now"
        rt.schedule_reply(cid)

    elif cmd == "edit_message":
        cid = msg.get("channel_id") or active_channel_id(store)
        m = find_message(store, cid, msg.get("message_id"))
        text = (msg.get("text") or "").strip()
        if m and text:
            m["body"] = text
            m["edited"] = f"Edited at {now_label()}"

    elif cmd == "delete_message":
        cid = msg.get("channel_id") or active_channel_id(store)
        mid = msg.get("message_id")
        store["messages"][cid] = [x for x in store["messages"].get(cid, []) if x.get("id") != mid]
        if store.get("thread_id") == mid:
            store["thread_id"] = None
            if store.get("drawer") == "thread":
                store["drawer"] = None

    elif cmd == "toggle_reaction":
        cid = msg.get("channel_id") or active_channel_id(store)
        emoji = msg.get("emoji")
        if not emoji:
            return False
        m = find_message(store, cid, msg.get("message_id"))
        if m:
            if msg.get("reply_id"):
                for rep in (m.get("thread") or {}).get("replies", []):
                    if rep["id"] == msg["reply_id"]:
                        toggle_reaction_list(rep.setdefault("reactions", []), emoji)
                        break
            else:
                toggle_reaction_list(m.setdefault("reactions", []), emoji)

    elif cmd == "toggle_pin":
        cid = msg.get("channel_id") or active_channel_id(store)
        m = find_message(store, cid, msg.get("message_id"))
        if m:
            m["pinned"] = False if m.get("pinned") else "Pinned by Alex Rivera"

    elif cmd == "toggle_bookmark":
        cid = msg.get("channel_id") or active_channel_id(store)
        m = find_message(store, cid, msg.get("message_id"))
        if m:
            m["bookmarked"] = not bool(m.get("bookmarked"))

    elif cmd == "send_thread_reply":
        cid = msg.get("channel_id") or active_channel_id(store)
        tid = msg.get("thread_id") or store.get("thread_id")
        text = (msg.get("text") or "").strip()
        m = find_message(store, cid, tid)
        if not m or not text:
            return False
        now_ts = int(time.time())
        thread = m.setdefault("thread", {"unread": False, "last_reply": "just now", "replies": []})
        thread["replies"].append({
            "id": next_id(store, "t"),
            "author_id": "alex",
            "ts": now_ts,
            "date": "Today",
            "time": now_label(),
            "body": text,
            "reactions": [],
        })
        thread["last_reply"] = "just now"
        if store.get("also_send"):
            store["messages"].setdefault(cid, []).append({
                "id": next_id(store, "m"),
                "entry": "message",
                "author_id": "alex",
                "ts": now_ts,
                "date": "Today",
                "time": now_label(),
                "short_time": now_label(),
                "body": text,
                "reply_to": {"author": member_of(store, m.get("author_id"))["name"], "text": (m.get("body") or "")[:64]},
                "reactions": [],
            })
        rt.schedule_reply(cid, thread_id=tid)

    elif cmd == "toggle_also_send":
        store["also_send"] = not bool(store.get("also_send"))

    elif cmd == "vote_poll":
        cid = msg.get("channel_id") or active_channel_id(store)
        m = find_message(store, cid, msg.get("message_id"))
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
        cid = msg.get("channel_id") or active_channel_id(store)
        m = find_message(store, cid, msg.get("message_id"))
        if m and m.get("poll"):
            m["poll"]["closed"] = True
            m["poll"]["remaining"] = "Poll closed"

    elif cmd == "audio_toggle":
        cid = msg.get("channel_id") or active_channel_id(store)
        m = find_message(store, cid, msg.get("message_id"))
        if m and m.get("audio"):
            a = m["audio"]
            a["playing"] = not bool(a.get("playing"))
            if a["playing"] and a.get("progress", 0) >= 0.99:
                a["progress"] = 0.0
                a["elapsed"] = 0

    elif cmd == "audio_seek":
        cid = msg.get("channel_id") or active_channel_id(store)
        m = find_message(store, cid, msg.get("message_id"))
        ratio = msg.get("progress")
        if m and m.get("audio") and isinstance(ratio, (int, float)):
            clamped = max(0.0, min(1.0, float(ratio)))
            m["audio"]["progress"] = clamped
            m["audio"]["elapsed"] = round(clamped * float(m["audio"].get("duration", 42)), 1)

    elif cmd == "audio_speed":
        cid = msg.get("channel_id") or active_channel_id(store)
        m = find_message(store, cid, msg.get("message_id"))
        if m and m.get("audio"):
            speeds = [1.0, 1.5, 2.0]
            cur = float(m["audio"].get("speed", 1.0))
            m["audio"]["speed"] = speeds[(speeds.index(cur) + 1) % len(speeds)] if cur in speeds else 1.5

    elif cmd == "audio_transcript":
        cid = msg.get("channel_id") or active_channel_id(store)
        m = find_message(store, cid, msg.get("message_id"))
        if m and m.get("audio"):
            m["audio"]["transcript_open"] = not bool(m["audio"].get("transcript_open"))

    elif cmd == "reveal_media":
        cid = msg.get("channel_id") or active_channel_id(store)
        m = find_message(store, cid, msg.get("message_id"))
        idx = msg.get("index")
        if m and isinstance(m.get("media"), list) and isinstance(idx, int) and 1 <= idx <= len(m["media"]):
            m["media"][idx - 1]["revealed"] = not bool(m["media"][idx - 1].get("revealed"))

    elif cmd == "dismiss_embed":
        cid = msg.get("channel_id") or active_channel_id(store)
        m = find_message(store, cid, msg.get("message_id"))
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
            m = member_of(store, mid)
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
        open_channel(store, dm_id)
        if text:
            handle(store, {"cmd": "send_message", "channel_id": dm_id, "text": text}, rt)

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
                handle(store, {"cmd": "quick_dm", "member_id": ids[0]}, rt)
            else:
                dm_id = next_id(store, "dm-")
                names = [member_of(store, i)["name"].split()[0] for i in ids]
                title = ", ".join(names[:3]) + (f" +{len(names) - 3}" if len(names) > 3 else "")
                store["channels"][dm_id] = {
                    "id": dm_id,
                    "workspace_id": store.get("workspace_id", "hq"),
                    "name": title,
                    "kind": "dm",
                    "is_dm": True,
                    "dm_members": ids + ["alex"],
                    "topic": ", ".join(member_of(store, i)["name"] for i in ids + ["alex"]),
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
                        "id": next_id(store, "sys"),
                        "entry": "system",
                        "kind": "join",
                        "time": now_label(),
                        "parts": [{"text": "Alex Rivera", "strong": True}, {"text": f"started a group DM with {title}", "muted": True}],
                    }
                ]
                open_channel(store, dm_id)
                rt.set_toast(f"Created group DM with {title}")
        else:
            rt.set_toast("Invited " + ", ".join(member_of(store, i)["name"] for i in ids))

    elif cmd == "join_voice":
        vc_id = msg.get("channel_id") or "design-lounge"
        vc = next((v for v in store.get("voice_channels", []) if v["id"] == vc_id), None)
        if vc:
            for other in store.get("voice_channels", []):
                other["participants"] = [p for p in other.get("participants", []) if p["id"] != "alex"]
            vc["participants"].append({
                "id": "alex",
                "speaking": False,
                "muted": bool(member_of(store, "alex").get("muted")),
                "deafened": bool(member_of(store, "alex").get("deafened")),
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
        rt.set_toast("Disconnected from voice channel", "muted")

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
                "id": next_id(store, "hc"),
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
                handle(store, {"cmd": "join_voice", "channel_id": "design-lounge", "open_stage": True}, rt)
            else:
                mid = item.get("message_id")
                open_channel(store, item.get("channel_id"), item.get("workspace_id"), focus_msg=mid)
                if item.get("open_thread") and mid:
                    store["thread_id"] = mid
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
        parts = str(msg.get("id") or "").split(":")
        if len(parts) >= 2:
            cid, mid = parts[0], parts[1]
            reply_id = parts[2] if len(parts) >= 3 else None
            open_channel(store, cid, focus_msg=mid, focus_reply=reply_id)
            if reply_id:
                store["thread_id"] = mid
                store["drawer"] = "thread"

    elif cmd == "jump_message":
        cid = msg.get("channel_id") or active_channel_id(store)
        mid = msg.get("message_id")
        if mid:
            open_channel(store, cid, focus_msg=mid)

    else:
        return False

    rt.save()
    return True
