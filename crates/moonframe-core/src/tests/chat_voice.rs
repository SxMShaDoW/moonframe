//! Coverage for voice channel, huddle bar, and call stage components and demos.

use super::*;

const VOICE_COMPONENTS: &[&str] = &[
    "avatar",
    "avatar-stack",
    "icon-button",
    "voice-channel-item",
    "huddle-bar",
    "call-stage",
];

fn fixture(source: &str) -> (tempfile::TempDir, Workspace) {
    let dir = app(&[("voice", source)]);
    let builtins = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../app/components");
    for name in VOICE_COMPONENTS {
        write(
            dir.path(),
            &format!("components/{name}.luau"),
            &fs::read_to_string(builtins.join(format!("{name}.luau"))).unwrap(),
        );
    }
    let workspace = Workspace::open(dir.path(), false);
    assert!(
        workspace.problems().is_empty(),
        "{:?}",
        workspace.problems()
    );
    (dir, workspace)
}

fn demo(name: &str) -> (tempfile::TempDir, Workspace) {
    let path = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join(format!("../../app/components/demos/{name}.luau"));
    fixture(&fs::read_to_string(path).unwrap())
}

fn tree(workspace: &Workspace) -> &Node {
    let slot = workspace.slot("voice").unwrap();
    assert!(slot.error().is_none(), "{:?}", slot.error());
    assert!(slot.broken().is_empty(), "{:?}", slot.broken());
    slot.view().unwrap()
}

fn walk<'a>(node: &'a Node, visit: &mut impl FnMut(&'a Node)) {
    visit(node);
    match node {
        Node::Stack(stack) => {
            for child in &stack.children {
                walk(child, visit);
            }
        },
        Node::Panel(panel) => {
            for child in &panel.children {
                walk(child, visit);
            }
        },
        Node::Popover(popover) => {
            for child in &popover.anchor {
                walk(child, visit);
            }
            walk(&popover.content, visit);
        },
        _ => {},
    }
}

fn has_text(workspace: &Workspace, target: &str) -> bool {
    let mut found = false;
    walk(tree(workspace), &mut |node| {
        if let Node::Text(text) = node
            && text.text == target
        {
            found = true;
        }
    });
    found
}

fn has_class(workspace: &Workspace, target: &str) -> bool {
    let mut found = false;
    walk(tree(workspace), &mut |node| {
        if let Node::Stack(stack) = node
            && stack.look.class.iter().any(|class| class == target)
        {
            found = true;
        }
    });
    found
}

fn count_class(workspace: &Workspace, target: &str) -> usize {
    let mut total = 0;
    walk(tree(workspace), &mut |node| {
        if let Node::Stack(stack) = node
            && stack.look.class.iter().any(|class| class == target)
        {
            total += 1;
        }
    });
    total
}

fn has_tooltip(workspace: &Workspace, target: &str) -> bool {
    let mut found = false;
    walk(tree(workspace), &mut |node| {
        let tooltip = match node {
            Node::Stack(stack) => stack.extras.tooltip.as_deref(),
            Node::Text(text) => text.extras.tooltip.as_deref(),
            Node::Icon(icon) => icon.extras.tooltip.as_deref(),
            Node::Button(button) => button.extras.tooltip.as_deref(),
            _ => None,
        };
        if tooltip == Some(target) {
            found = true;
        }
    });
    found
}

fn has_icon(workspace: &Workspace, name: &str) -> bool {
    let mut found = false;
    walk(tree(workspace), &mut |node| {
        if let Node::Icon(icon) = node
            && icon.name.name() == name
        {
            found = true;
        }
    });
    found
}

#[test]
fn voice_channel_item_renders_capacity_speaking_ring_and_badges() {
    let (_dir, mut workspace) = fixture(
        r#"
local voice_channel = use "voice-channel-item"
return mod {
  init = function() return { collapsed = false } end,
  update = function(state, msg)
    if msg == "collapse" then state.collapsed = not state.collapsed end
  end,
  view = function(state)
    return voice_channel {
      name = "Design Critique",
      connected = true,
      capacity = 10,
      collapsed = state.collapsed,
      msg = "join",
      invite_msg = "invite",
      settings_msg = "settings",
      participants = {
        { name = "Maya Lin", speaking = true, streaming = true },
        { name = "Noah Brooks", video = true },
        { name = "Priya Patel", muted = true, deafened = true },
      },
    }
  end,
}
"#,
    );
    assert!(has_text(&workspace, "Design Critique"));
    assert!(has_text(&workspace, "3 / 10"));
    assert!(has_text(&workspace, "Maya Lin"));
    assert!(has_text(&workspace, "LIVE"));
    assert!(has_class(&workspace, "vci-row-connected"));
    assert_eq!(count_class(&workspace, "vci-participant"), 3);
    assert_eq!(count_class(&workspace, "vci-ring-speaking"), 1);
    assert!(has_class(&workspace, "vci-badge-video"));
    assert!(has_class(&workspace, "vci-badge-danger"));
    assert!(has_tooltip(&workspace, "Invite to channel"));
    assert!(has_tooltip(&workspace, "Channel settings"));

    workspace.send("voice", "voice", Data::from("collapse"));
    assert_eq!(count_class(&workspace, "vci-participant"), 0);
}

#[test]
fn voice_channel_item_demo_switches_channels_and_toggles_speaking() {
    let (_dir, mut workspace) = demo("voice-channel-item");
    assert!(has_text(&workspace, "Design Critique"));
    assert!(has_text(&workspace, "Engineering Standup"));
    assert!(has_text(&workspace, "Connected to Design Critique."));

    workspace.send("voice", "voice", Data::map([("join", Data::from("eng"))]));
    assert!(has_text(&workspace, "Joined eng."));

    workspace.send(
        "voice",
        "voice",
        Data::map([
            ("speak", Data::from("design")),
            ("participant", Data::from("maya")),
        ]),
    );
    assert!(has_text(&workspace, "Maya Lin stopped speaking."));

    workspace.send(
        "voice",
        "voice",
        Data::map([("invite", Data::from("Design Critique"))]),
    );
    assert!(has_text(
        &workspace,
        "Copied invite link for Design Critique."
    ));
}

#[test]
fn huddle_bar_renders_signal_quality_reconnecting_and_avatar_modes() {
    let (_dir, mut workspace) = fixture(
        r#"
local huddle_bar = use "huddle-bar"
return mod {
  init = function()
    return { status = "connected", quality = "good", latency = 24, stacked = false, muted = false }
  end,
  update = function(state, msg)
    if msg == "poor" then
      state.quality = "poor"
      state.latency = 320
    elseif msg == "drop" then
      state.status = "reconnecting"
    elseif msg == "stack" then
      state.stacked = true
    elseif msg == "mute" then
      state.muted = true
    end
  end,
  view = function(state)
    local people = if state.stacked
      then { { name = "Maya Lin" }, { name = "Noah Brooks" } }
      else { { name = "Maya Lin", speaking = true }, { name = "Noah Brooks", speaking = false } }
    return huddle_bar {
      channel = "Design Critique",
      status = state.status,
      quality = state.quality,
      latency = state.latency,
      duration = "14:32",
      participants = people,
      muted = state.muted,
      deafened = false,
      sharing = true,
      video = false,
      mute_msg = "mute",
      deafen_msg = "deafen",
      share_msg = "share",
      video_msg = "video",
      expand_msg = "expand",
      leave_msg = "leave",
    }
  end,
}
"#,
    );
    assert!(has_text(&workspace, "Voice Connected"));
    assert!(has_text(&workspace, "Design Critique"));
    assert!(has_text(&workspace, "14:32"));
    assert!(has_tooltip(&workspace, "Good connection · 24 ms"));
    assert_eq!(count_class(&workspace, "huddle-bar-sig-good"), 3);
    assert_eq!(count_class(&workspace, "huddle-bar-avatar-speaking"), 1);
    assert!(has_class(&workspace, "huddle-bar-ctrl-live"));

    workspace.send("voice", "voice", Data::from("poor"));
    assert!(has_tooltip(&workspace, "Poor connection · 320 ms"));
    assert_eq!(count_class(&workspace, "huddle-bar-sig-poor"), 1);

    workspace.send("voice", "voice", Data::from("drop"));
    assert!(has_text(&workspace, "Reconnecting…"));
    assert!(has_icon(&workspace, "wifi-off"));

    workspace.send("voice", "voice", Data::from("stack"));
    assert!(has_class(&workspace, "avatar-stack"));

    workspace.send("voice", "voice", Data::from("mute"));
    assert!(has_class(&workspace, "huddle-bar-ctrl-danger"));
}

#[test]
fn huddle_bar_demo_toggles_controls_and_disconnects() {
    let (_dir, mut workspace) = demo("huddle-bar");
    assert!(has_text(&workspace, "Voice Connected"));
    assert_eq!(count_class(&workspace, "huddle-bar-avatar-ring"), 3);
    assert!(has_text(&workspace, "+1"));

    for msg in [
        "mute",
        "deafen",
        "share",
        "video",
        "cycle-quality",
        "toggle-status",
    ] {
        workspace.send("voice", "voice", Data::from(msg));
        let _ = tree(&workspace);
    }
    assert!(has_text(&workspace, "Reconnecting…"));

    workspace.send("voice", "voice", Data::from("leave"));
    assert!(has_text(&workspace, "Not in a huddle."));

    workspace.send("voice", "voice", Data::from("rejoin"));
    assert!(has_text(&workspace, "Voice Connected"));
}

#[test]
fn call_stage_renders_grid_spotlight_media_and_empty_states() {
    let (_dir, mut workspace) = fixture(
        r#"
local call_stage = use "call-stage"
return mod {
  init = function() return { layout = "grid", pinned = nil, empty = false, side = false } end,
  update = function(state, msg)
    if msg == "spotlight" then
      state.layout = "spotlight"
      state.pinned = "noah"
    elseif msg == "side" then
      state.side = true
    elseif msg == "empty" then
      state.empty = true
    end
  end,
  view = function(state)
    local participants = if state.empty then {} else {
      {
        id = "maya",
        name = "Maya Lin",
        speaking = true,
        presenting = true,
        content = ui.text { "Shared Deck" },
      },
      { id = "noah", name = "Noah Brooks", hand_raised = true },
      { id = "priya", name = "Priya Patel", muted = true },
      { id = "you", name = "Alex Kim", is_self = true },
    }
    return call_stage {
      title = "Design Review Huddle",
      duration = "24:18",
      layout = state.layout,
      pinned = state.pinned,
      participants = participants,
      layout_msg = "layout",
      pin_msg = "pin",
      invite_msg = "invite",
      popout_msg = "popout",
      mute_msg = "mute",
      camera_msg = "camera",
      share_msg = "share",
      hand_msg = "hand",
      reaction_msg = "react",
      chat_msg = "chat",
      participants_msg = "participants",
      settings_msg = "settings",
      leave_msg = "leave",
      side_panel = if state.side then ui.text { "Chat Drawer" } else nil,
    }
  end,
}
"#,
    );
    assert!(has_text(&workspace, "Design Review Huddle"));
    assert!(has_text(&workspace, "24:18"));
    assert!(has_text(&workspace, "Shared Deck"));
    assert!(has_text(&workspace, "Presenting"));
    assert!(has_text(&workspace, "Hand raised"));
    assert!(has_text(&workspace, "Alex Kim (You)"));
    assert_eq!(count_class(&workspace, "call-stage-grid-row"), 2);
    assert_eq!(count_class(&workspace, "call-stage-tile"), 4);
    assert_eq!(count_class(&workspace, "call-stage-tile-speaking"), 1);
    assert!(has_class(&workspace, "call-stage-leave"));
    let mut dock_wraps = false;
    walk(tree(&workspace), &mut |node| {
        if let Node::Stack(stack) = node
            && stack
                .look
                .class
                .iter()
                .any(|class| class == "call-stage-dock")
        {
            dock_wraps = stack.wrap;
        }
    });
    assert!(dock_wraps, "call-stage-dock should wrap in narrow panes");

    workspace.send("voice", "voice", Data::from("spotlight"));
    assert_eq!(count_class(&workspace, "call-stage-tile-spotlight"), 1);
    assert_eq!(count_class(&workspace, "call-stage-tile-compact"), 3);
    assert!(has_class(&workspace, "call-stage-pin-active"));

    workspace.send("voice", "voice", Data::from("side"));
    assert!(has_text(&workspace, "Chat Drawer"));

    workspace.send("voice", "voice", Data::from("empty"));
    assert!(has_text(&workspace, "Waiting for others to join…"));
}

#[test]
fn call_stage_demo_drives_layout_pinning_panels_and_leave_rejoin() {
    let (_dir, mut workspace) = demo("call-stage");
    assert!(has_text(&workspace, "Design Review Huddle"));
    assert_eq!(count_class(&workspace, "call-stage-grid-row"), 2);

    workspace.send(
        "voice",
        "voice",
        Data::map([
            ("msg", Data::from("pin")),
            ("participant", Data::from("maya")),
            ("pinned", Data::from(true)),
        ]),
    );
    assert!(has_text(&workspace, "Q4 Design System Tokens.fig"));
    assert_eq!(count_class(&workspace, "call-stage-tile-spotlight"), 1);

    workspace.send("voice", "voice", Data::from("chat"));
    assert!(has_text(&workspace, "In-call Chat"));

    workspace.send("voice", "voice", Data::from("participants"));
    assert!(has_text(&workspace, "Participants (4)"));

    workspace.send("voice", "voice", Data::from("leave"));
    assert!(has_text(&workspace, "You left Design Review Huddle."));

    workspace.send("voice", "voice", Data::from("rejoin"));
    assert!(has_text(&workspace, "Design Review Huddle"));
}
