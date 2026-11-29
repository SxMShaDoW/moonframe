use {
    super::*,
    crate::{Roots, Scroll},
};

const COMPONENTS: &[&str] = &[
    // keep-sorted start
    "date-divider",
    "jump-to-present",
    "message-actions",
    "message-row",
    "reaction-bar",
    "system-message",
    "thread-panel",
    "thread-summary",
    "typing-indicator",
    // keep-sorted end
];

fn app_dir() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../app")
}

/// Opens a throwaway mod layered over the real `app/` toolbox so tests exercise
/// the actual component sources and styles.
fn render(source: &str) -> Node {
    let dir = app(&[("probe", source)]);
    let roots = Roots::bundled(app_dir(), vec![], crate::AppLayer {
        path: dir.path().to_owned(),
        keep: vec![],
    });
    let workspace = Workspace::open_with(roots, false, None);
    let slot = workspace.slot("probe").unwrap();
    assert_eq!(
        slot.error().map(ToString::to_string),
        None,
        "view error: {:?}",
        slot.error()
    );
    assert!(
        slot.broken().is_empty(),
        "broken nodes: {:?}",
        slot.broken()
    );
    slot.view().unwrap().clone()
}

fn walk(node: &Node, visit: &mut dyn FnMut(&Node)) {
    visit(node);
    match node {
        Node::Stack(stack) => {
            for child in &stack.children {
                walk(child, visit);
            }
        },
        Node::Panel(panel) => {
            for child in &panel.actions {
                walk(child, visit);
            }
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
        Node::Overlay(overlay) => walk(&overlay.content, visit),
        Node::Split(split) => {
            for pane in &split.panes {
                for child in &pane.children {
                    walk(child, visit);
                }
            }
        },
        Node::List(list) => {
            for row in &list.rows {
                walk(row, visit);
            }
        },
        _ => {},
    }
}

fn texts(node: &Node) -> Vec<String> {
    let mut out = Vec::new();
    walk(node, &mut |n| match n {
        Node::Text(t) => out.push(t.text.clone()),
        Node::Button(b) => {
            if !b.label.is_empty() {
                out.push(b.label.clone());
            }
        },
        Node::Markdown(m) => out.push(m.text.clone()),
        _ => {},
    });
    out
}

fn has_class(node: &Node, class: &str) -> bool {
    let mut found = false;
    walk(node, &mut |n| {
        let look = match n {
            Node::Stack(s) => Some(&s.look),
            Node::Text(t) => Some(&t.look),
            Node::Button(b) => Some(&b.look),
            Node::Icon(i) => Some(&i.look),
            Node::Input(i) => Some(&i.look),
            Node::Markdown(m) => Some(&m.look),
            Node::Popover(p) => Some(&p.look),
            _ => None,
        };
        if let Some(look) = look
            && look.class.iter().any(|c| c == class)
        {
            found = true;
        }
    });
    found
}

#[test]
fn all_chat_message_components_preview_and_demos_load_cleanly() {
    let mut workspace = Workspace::open(app_dir().as_path(), false);
    for &name in COMPONENTS {
        let component = workspace
            .components()
            .iter()
            .find(|c| c.name == name)
            .unwrap_or_else(|| panic!("missing component {name}"));
        assert_eq!(component.category, "Messaging", "{name}");
        assert!(
            component.preview.is_ok(),
            "{name} preview failed: {:?}",
            component.preview
        );
        let demo = component
            .demo
            .as_ref()
            .unwrap_or_else(|| panic!("{name} has no demo"));
        assert!(demo.path.is_some(), "{name} should have its own demo file");
        let (_, slot) = workspace.demo(name).unwrap();
        assert_eq!(slot.error().map(ToString::to_string), None, "demo:{name}");
        assert!(
            slot.broken().is_empty(),
            "demo:{name} broken: {:?}",
            slot.broken()
        );
    }

    // Drive representative interactions through each live demo.
    let interactions: &[(&str, Data)] = &[
        ("reaction-bar", Data::from("toggle-picker")),
        ("reaction-bar", Data::map([("react", Data::from("👍"))])),
        ("date-divider", Data::from("toggle-align")),
        ("thread-summary", Data::from("add-reply")),
        ("system-message", Data::from("join-call")),
        ("typing-indicator", Data::from("step")),
        ("typing-indicator", Data::from("more")),
        ("jump-to-present", Data::from("arrive")),
        ("jump-to-present", Data::from("mark-read")),
        ("message-actions", Data::from("bookmark")),
        ("message-actions", Data::from("toggle-more")),
        ("message-row", Data::from("edit")),
        (
            "message-row",
            Data::map([
                ("msg", Data::from("edit-save")),
                ("value", Data::from("Updated via shortcut")),
            ]),
        ),
        ("message-row", Data::from("edit")),
        (
            "message-row",
            Data::map([
                ("msg", Data::from("edit-cancel")),
                ("value", Data::from("")),
            ]),
        ),
        ("message-row", Data::from("retry")),
        ("thread-panel", Data::from("toggle-also")),
        (
            "thread-panel",
            Data::map([
                ("send", Data::from(true)),
                ("value", Data::from("Ship it!")),
            ]),
        ),
    ];
    for (name, msg) in interactions {
        let send = Action::Send {
            to: None,
            msg: msg.clone(),
        };
        workspace.dispatch(&format!("demo:{name}"), &send);
        let (_, slot) = workspace.demo(name).unwrap();
        assert_eq!(
            slot.error().map(ToString::to_string),
            None,
            "demo:{name} after {msg:?}"
        );
        assert!(
            slot.broken().is_empty(),
            "demo:{name} broken after {msg:?}: {:?}",
            slot.broken()
        );
    }
}

#[test]
fn message_row_supports_full_compact_edit_delivery_and_composed_widgets() {
    let full = render(
        r##"
local message_row = use "message-row"
return mod { view = function()
  return message_row {
    id = "m1",
    author = "Priya Shah",
    color = "#8b7cf6",
    badge = "BOT",
    time = "2:14 PM",
    time_tooltip = "Today at 2:14:08 PM",
    edited = "Edited 2:15 PM",
    pinned = "Pinned by Alex",
    bookmarked = true,
    mentioned = true,
    reply_to = { author = "Sam", text = "Original note", msg = "jump-orig" },
    body = "Hello **world**",
    status = "failed",
    retry = "retry-m1",
    seen_by = { "Sam", "Alex" },
    reactions = { { emoji = "👍", count = 3, mine = true } },
    thread = { participants = { "Sam" }, count = 2, last_reply = "1m ago", unread = true, msg = "open" },
    actions = { reply = "open", edit = "edit-m1" },
    ui.text { "Attachment slot" },
  }
end }
"##,
    );
    let all = texts(&full);
    for expected in [
        "Pinned by Alex",
        "Saved for later",
        "@Sam",
        "Original note",
        "Priya Shah",
        "BOT",
        "2:14 PM",
        "(edited)",
        "Hello **world**",
        "Attachment slot",
        "Failed to send",
        "Retry",
        "👍",
        "3",
        "2 replies",
        "Seen by",
    ] {
        assert!(
            all.iter().any(|t| t == expected),
            "missing {expected} in {all:?}"
        );
    }
    assert!(has_class(&full, "message-row-mentioned"));
    assert!(has_class(&full, "message-row-badge-accent"));
    assert!(has_class(&full, "reaction-bar-pill-mine"));
    assert!(has_class(&full, "thread-summary-dot"));
    assert!(has_class(&full, "message-actions"));

    let compact = render(
        r#"
local message_row = use "message-row"
return mod { view = function()
  return message_row {
    author = "Priya Shah",
    compact = true,
    markdown = false,
    time = "2:15 PM",
    short_time = "2:15",
    body = "Grouped follow-up",
    hovered = false,
    actions = { reply = "open" },
  }
end }
"#,
    );
    let compact_texts = texts(&compact);
    assert!(compact_texts.iter().any(|t| t == "2:15"));
    assert!(compact_texts.iter().any(|t| t == "Grouped follow-up"));
    assert!(!compact_texts.iter().any(|t| t == "Priya Shah"));
    assert!(has_class(&compact, "message-row-compact"));
    assert!(!has_class(&compact, "message-actions"));

    let editing = render(
        r#"
local message_row = use "message-row"
return mod { view = function()
  return message_row {
    id = "e1",
    author = "You",
    time = "2:20 PM",
    body = "Old text",
    editing = true,
    edit_value = "New draft",
    edit_change = "chg",
    edit_save = "save",
    edit_cancel = "cancel",
  }
end }
"#,
    );
    let mut found_input = false;
    walk(&editing, &mut |n| {
        if let Node::Input(input) = n {
            assert!(input.multiline);
            assert_eq!(input.value.as_deref(), Some("New draft"));
            found_input = true;
        }
    });
    assert!(found_input, "expected multiline edit input");
    let edit_texts = texts(&editing);
    assert!(edit_texts.iter().any(|t| t == "Save"));
    assert!(edit_texts.iter().any(|t| t == "Cancel"));
}

#[test]
fn reaction_bar_and_message_actions_render_pills_and_popovers() {
    let bar = render(
        r#"
local reaction_bar = use "reaction-bar"
return mod { view = function()
  return reaction_bar {
    reactions = {
      { emoji = "👍", count = 2, mine = true },
      { emoji = "🔥", count = 0 },
      { emoji = "🎉", count = 5 },
    },
    add_reaction = "toggle",
    picker = true,
    picker_open = true,
  }
end }
"#,
    );
    let Node::Stack(bar_row) = &bar else {
        panic!("expected reaction-bar row");
    };
    let pills: Vec<Vec<String>> = bar_row
        .children
        .iter()
        .filter(|child| {
            matches!(child, Node::Stack(s) if s.look.class.iter().any(|c| c == "reaction-bar-pill"))
        })
        .map(texts)
        .collect();
    assert_eq!(
        pills.len(),
        2,
        "zero-count reactions should be omitted: {pills:?}"
    );
    assert!(pills[0].iter().any(|t| t == "👍"));
    assert!(pills[1].iter().any(|t| t == "5"));
    assert!(!pills.iter().flatten().any(|t| t == "🔥"));
    let mut has_open_popover = false;
    walk(&bar, &mut |n| {
        if let Node::Popover(p) = n
            && p.open
        {
            has_open_popover = true;
        }
    });
    assert!(has_open_popover, "expected open emoji picker popover");

    let toolbar = render(
        r#"
local message_actions = use "message-actions"
return mod { view = function()
  return message_actions {
    quick_reactions = { "👍", "👀" },
    add_reaction = "add",
    reply = "reply",
    forward = "fwd",
    bookmark = "bm",
    bookmarked = true,
    pin = "pin",
    pinned = true,
    edit = "edit",
    delete = "del",
    more = "more",
    more_open = true,
    more_items = { { id = "copy", label = "Copy link", icon = "link" } },
  }
end }
"#,
    );
    let toolbar_texts = texts(&toolbar);
    assert!(toolbar_texts.iter().any(|t| t == "👍"));
    assert!(toolbar_texts.iter().any(|t| t == "Copy link"));
    assert!(has_class(&toolbar, "message-actions-btn-danger"));
}

#[test]
fn date_divider_thread_summary_and_system_message_render_variants() {
    let unread = render(
        r#"
local date_divider = use "date-divider"
return mod { view = function()
  return date_divider { unread = true, label = "New", align = "end" }
end }
"#,
    );
    assert!(has_class(&unread, "date-divider-line-danger"));
    assert!(has_class(&unread, "date-divider-pill-danger"));
    let Node::Stack(row) = &unread else {
        panic!("expected row");
    };
    // align = "end" renders only the leading line and the pill.
    assert_eq!(row.children.len(), 2);

    let summary = render(
        r#"
local thread_summary = use "thread-summary"
return mod { view = function()
  return thread_summary { participants = { "Sam" }, count = 1, last_reply = "Just now", unread = true, msg = "open" }
end }
"#,
    );
    let sum_texts = texts(&summary);
    assert!(sum_texts.iter().any(|t| t == "1 reply"));
    assert!(sum_texts.iter().any(|t| t == "Just now"));
    assert!(has_class(&summary, "avatar-stack"));

    let sys = render(
        r#"
local system_message = use "system-message"
return mod { view = function()
  return system_message {
    kind = "pin",
    parts = { { text = "Alex", strong = true }, { text = "pinned a message", muted = true } },
    time = "2:14 PM",
    action = { label = "View", msg = "view" },
  }
end }
"#,
    );
    let sys_texts = texts(&sys);
    assert!(sys_texts.iter().any(|t| t == "Alex"));
    assert!(sys_texts.iter().any(|t| t == "pinned a message"));
    assert!(sys_texts.iter().any(|t| t == "2:14 PM"));
    assert!(sys_texts.iter().any(|t| t == "View"));
    assert!(has_class(&sys, "system-message-icon-warning"));
}

#[test]
fn typing_indicator_formats_counts_and_respects_reserve() {
    let column = render(
        r#"
local typing_indicator = use "typing-indicator"
return mod { view = function()
  return ui.column {
    typing_indicator { people = { "Sam" } },
    typing_indicator { people = { "Sam", "Alex" } },
    typing_indicator { people = { "Sam", "Alex", "Priya" } },
    typing_indicator { people = { "Sam", "Alex", "Priya", "Mia" } },
    typing_indicator { people = {}, reserve = true },
  }
end }
"#,
    );
    let Node::Stack(rows) = &column else {
        panic!("expected column");
    };
    let cases: &[&[&str]] = &[
        &["Sam", " is typing…"],
        &["Sam and Alex", " are typing…"],
        &["Sam, Alex, and Priya", " are typing…"],
        &["Several people are typing…"],
    ];
    for (index, expected) in cases.iter().enumerate() {
        let found = texts(&rows.children[index]);
        for piece in *expected {
            assert!(
                found.iter().any(|t| t == piece),
                "case {index}: missing {piece:?} in {found:?}"
            );
        }
    }
    let reserved = &rows.children[4];
    assert!(has_class(reserved, "typing-indicator"));
    assert!(texts(reserved).is_empty());
}

#[test]
fn jump_to_present_and_thread_panel_cover_scroll_and_composer_slots() {
    let bottom = render(
        r#"
local jump_to_present = use "jump-to-present"
return mod { view = function()
  return jump_to_present {
    mode = "bottom",
    count = 3,
    jump = "go",
    mark_read = "read-bottom",
    dismiss = "dismiss-bottom",
    floating = true,
  }
end }
"#,
    );
    let bottom_texts = texts(&bottom);
    assert!(bottom_texts.iter().any(|t| t == "3 new messages"));
    assert!(bottom_texts.iter().any(|t| t == "Jump to present"));
    assert!(bottom_texts.iter().any(|t| t == "Mark as read"));
    assert!(has_class(&bottom, "jump-to-present-bottom-close"));
    let Node::Stack(pill) = &bottom else {
        panic!("expected stack");
    };
    assert!(pill.frame.float.is_some());

    let top = render(
        r#"
local jump_to_present = use "jump-to-present"
return mod { view = function()
  return jump_to_present { mode = "top", count = 12, since = "2:14 PM", jump = "go", mark_read = "read", dismiss = "x" }
end }
"#,
    );
    let top_texts = texts(&top);
    assert!(
        top_texts
            .iter()
            .any(|t| t == "12 unread messages since 2:14 PM")
    );
    assert!(top_texts.iter().any(|t| t == "Mark as read"));

    let panel = render(
        r##"
local thread_panel = use "thread-panel"
local message_row = use "message-row"
local composer = use "composer"
return mod { view = function()
  return thread_panel {
    channel = "#engineering",
    close = "close",
    parent = { author = "Priya", time = "2:14 PM", body = "Parent body" },
    also_send = true,
    also_send_msg = "toggle-also",
    typing = { "Sam" },
    composer = composer { id = "t1", placeholder = "Reply…", change = "c", submit = "s", send = "s" },
    message_row { author = "Sam", time = "2:15 PM", body = "First reply" },
    message_row { author = "Alex", time = "2:16 PM", body = "Second reply" },
  }
end }
"##,
    );
    let panel_texts = texts(&panel);
    for expected in [
        "Thread",
        "#engineering",
        "Parent body",
        "2 replies",
        "First reply",
        "Second reply",
        "Sam",
        " is typing…",
        "Also send to #engineering",
    ] {
        assert!(
            panel_texts.iter().any(|t| t == expected),
            "missing {expected:?} in {panel_texts:?}"
        );
    }
    let mut found_follow_scroll = false;
    walk(&panel, &mut |n| {
        if let Node::Stack(s) = n
            && s.frame.scroll != Scroll::No
            && s.frame.follow
        {
            found_follow_scroll = true;
        }
    });
    assert!(
        found_follow_scroll,
        "thread-panel reply list must use follow = true"
    );
}

#[test]
fn targeted_components_keep_destinations_and_multiple_header_actions() {
    let tree = render(
        r##"
local date_divider = use "date-divider"
local jump_to_present = use "jump-to-present"
local message_row = use "message-row"
local system_message = use "system-message"
local thread_panel = use "thread-panel"
local thread_summary = use "thread-summary"
return mod { view = function()
  return ui.column {
    date_divider { label = "Today", to = "chat-mod" },
    thread_summary { count = 2, to = "chat-mod" },
    jump_to_present { count = 1, to = "chat-mod" },
    system_message {
      kind = "join",
      to = "chat-mod",
      parts = {
        { text = "Sam", strong = true, msg = "open-sam" },
        { text = "joined", muted = true },
        { tag = "#ops", tone = "accent" },
      },
      action = { label = "View", msg = "view-join" },
    },
    message_row {
      author = "Priya",
      time = "2:14 PM",
      reply_to = { author = "Sam", text = "Context without click" },
      body = "Targeted row with no root pointer or context",
      reactions = { { emoji = "👍", count = 1 } },
      to = "chat-mod",
    },
    thread_panel {
      channel = "#ops",
      close = "close",
      to = "chat-mod",
      header_actions = {
        ui.button { "Mute", msg = "mute", to = "chat-mod" },
        ui.button { "Pin", msg = "pin", to = "chat-mod" },
      },
      also_send = true,
      parent = {
        author = "Sam",
        time = "2:10 PM",
        body = "Parent message",
        reactions = { { emoji = "🚀", count = 2 } },
      },
    },
  }
end }
"##,
    );
    let all = texts(&tree);
    assert!(all.iter().any(|t| t == "Mute"));
    assert!(all.iter().any(|t| t == "Pin"));
    assert!(all.iter().any(|t| t == "Parent message"));
    assert!(all.iter().any(|t| t == "#ops"));
    // Both parent reaction and message-row reaction must target "chat-mod",
    // and targeted system-message parts/actions must forward "chat-mod".
    let mut targeted_reactions = 0;
    let mut targeted_system_actions = 0;
    walk(&tree, &mut |n| {
        if let Node::Stack(s) = n {
            if s.look.class.iter().any(|c| c == "reaction-bar-pill")
                && matches!(
                    &s.action,
                    Some(Action::Send { to: Some(dest), .. }) if dest == "chat-mod"
                )
            {
                targeted_reactions += 1;
            }
            if matches!(
                &s.action,
                Some(Action::Send { to: Some(dest), msg })
                    if dest == "chat-mod" && msg.as_str() == Some("open-sam")
            ) {
                targeted_system_actions += 1;
            }
        }
        if let Node::Button(b) = n
            && matches!(
                &b.action,
                Some(Action::Send { to: Some(dest), msg })
                    if dest == "chat-mod" && msg.as_str() == Some("view-join")
            )
        {
            targeted_system_actions += 1;
        }
    });
    assert_eq!(targeted_reactions, 2);
    assert_eq!(targeted_system_actions, 2);
}
