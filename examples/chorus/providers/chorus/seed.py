"""Seed fixture composer for Chorus's Demo Mode.

Combines organization data (`seed_org.py`) and conversation data
(`seed_messages.py`) into the initial store state.
"""

from copy import deepcopy

from seed_messages import make_activity, make_huddle, make_messages
from seed_org import make_channels, make_folders, make_members, make_voice_channels, make_workspaces


def make_seed():
    return deepcopy({
        "demo_mode": True,
        "view": "feed",
        "drawer": "thread",
        "workspace_id": "hq",
        "channel_id": "product-launch",
        "thread_id": "m3",
        "focused_message_id": None,
        "focused_reply_id": None,
        "focus_seq": 0,
        "profile_id": None,
        "picker_mode": None,
        "toast": None,
        "next_id": 100,
        "events_triggered": 0,
        "members": make_members(),
        "workspaces": make_workspaces(),
        "folders": make_folders(),
        "channels": make_channels(),
        "voice_channels": make_voice_channels(),
        "messages": make_messages(),
        "activity": make_activity(),
        "huddle": make_huddle(),
        "search": {"query": "", "tokens": [], "sort": "newest"},
        "typing": {},
        "also_send": False,
    })
