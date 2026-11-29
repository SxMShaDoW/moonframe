//! Tests for team-chat navigation components (`chat-ui-nav`):
//! `workspace-rail`, `channel-row`, `dm-row`, `channel-header`, and `channel-browser`.

use super::*;

const COMPONENTS: &[&str] = &[
    "channel-browser",
    "channel-header",
    "channel-row",
    "dm-row",
    "workspace-rail",
];

fn builtin_workspace() -> Workspace {
    let app = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../app");
    Workspace::open(app.as_path(), false)
}

fn collect_texts(node: &Node, out: &mut Vec<String>) {
    match node {
        Node::Text(text) => out.push(text.text.clone()),
        Node::Button(button) => {
            if !button.label.is_empty() {
                out.push(button.label.clone());
            }
        },
        Node::Badge(badge) => out.push(badge.text.clone()),
        Node::Stack(stack) => {
            for child in &stack.children {
                collect_texts(child, out);
            }
        },
        Node::Panel(panel) => {
            for child in &panel.children {
                collect_texts(child, out);
            }
        },
        Node::Popover(popover) => {
            for child in &popover.anchor {
                collect_texts(child, out);
            }
            if popover.open {
                collect_texts(&popover.content, out);
            }
        },
        _ => {},
    }
}

fn has_icon(node: &Node, name: &str) -> bool {
    match node {
        Node::Icon(icon) => icon.name.name() == name,
        Node::Button(button) => button.icon.as_ref().map(crate::IconName::name) == Some(name),
        Node::Stack(stack) => stack.children.iter().any(|child| has_icon(child, name)),
        Node::Panel(panel) => panel.children.iter().any(|child| has_icon(child, name)),
        Node::Popover(popover) => {
            popover.anchor.iter().any(|child| has_icon(child, name))
                || (popover.open && has_icon(&popover.content, name))
        },
        _ => false,
    }
}

fn has_class(node: &Node, class: &str) -> bool {
    match node {
        Node::Stack(stack) => {
            stack.look.class.iter().any(|c| c == class)
                || stack.children.iter().any(|child| has_class(child, class))
        },
        Node::Text(text) => text.look.class.iter().any(|c| c == class),
        Node::Icon(icon) => icon.look.class.iter().any(|c| c == class),
        Node::Button(button) => button.look.class.iter().any(|c| c == class),
        Node::Panel(panel) => {
            panel.look.class.iter().any(|c| c == class)
                || panel.children.iter().any(|child| has_class(child, class))
        },
        _ => false,
    }
}

fn demo_view(workspace: &Workspace, name: &str) -> Node {
    let (_, slot) = workspace
        .demo(name)
        .unwrap_or_else(|| panic!("missing demo for {name}"));
    assert_eq!(slot.error().map(ToString::to_string), None, "{name}");
    assert!(slot.broken().is_empty(), "{name}: {:?}", slot.broken());
    slot.view().expect("demo view").clone()
}

fn demo_texts(workspace: &Workspace, name: &str) -> Vec<String> {
    let view = demo_view(workspace, name);
    let mut texts = Vec::new();
    collect_texts(&view, &mut texts);
    texts
}

fn send_demo(workspace: &mut Workspace, name: &str, msg: Data) {
    let slot_name = format!("demo:{name}");
    let action = Action::Send { to: None, msg };
    workspace.dispatch(&slot_name, &action);
}

#[test]
fn chat_nav_components_register_with_valid_previews_and_demos() {
    let workspace = builtin_workspace();
    for name in COMPONENTS {
        let component = workspace
            .components()
            .iter()
            .find(|c| c.name == *name)
            .unwrap_or_else(|| panic!("missing component {name}"));
        assert_eq!(component.category, "Messaging", "{name}");
        assert!(!component.title.is_empty(), "{name}");
        assert!(!component.description.is_empty(), "{name}");
        assert!(!component.when.is_empty(), "{name}");
        assert!(!component.usage.is_empty(), "{name}");
        assert!(
            component.preview.is_ok(),
            "{name} preview failed: {:?}",
            component.preview
        );
        let demo = component.demo.as_ref().expect("interactive demo");
        assert!(
            demo.path.is_some(),
            "{name} should have a dedicated demo file"
        );
        let _ = demo_view(&workspace, name);
    }
}

#[test]
fn workspace_rail_switches_workspaces_toggles_folders_and_adds() {
    let mut workspace = builtin_workspace();
    let initial = demo_view(&workspace, "workspace-rail");
    assert!(has_class(&initial, "workspace-rail-pill"));
    assert!(has_class(&initial, "workspace-rail-dot"));
    assert!(has_class(&initial, "count-bubble"));
    assert!(has_class(&initial, "workspace-rail-folder-closed"));
    let texts = demo_texts(&workspace, "workspace-rail");
    assert!(texts.iter().any(|t| t == "Acme Eng"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "4"), "{texts:?}");

    // Selecting Design Guild clears its mention count.
    send_demo(
        &mut workspace,
        "workspace-rail",
        Data::map([("workspace", Data::from("design"))]),
    );
    let texts = demo_texts(&workspace, "workspace-rail");
    assert!(texts.iter().any(|t| t == "Design Guild"), "{texts:?}");
    assert!(!texts.iter().any(|t| t == "4"), "{texts:?}");

    // Expanding the Clients folder renders the open folder container and keeps
    // unread dots visible on unread workspaces inside it.
    send_demo(
        &mut workspace,
        "workspace-rail",
        Data::map([("workspace", Data::from("ops"))]),
    );
    send_demo(
        &mut workspace,
        "workspace-rail",
        Data::map([("toggle_folder", Data::from("clients"))]),
    );
    let expanded = demo_view(&workspace, "workspace-rail");
    assert!(has_class(&expanded, "workspace-rail-folder-open"));
    assert!(has_icon(&expanded, "folder-open"));
    assert!(has_class(&expanded, "workspace-rail-dot"));

    // Adding a workspace appends and selects Team 4.
    send_demo(
        &mut workspace,
        "workspace-rail",
        Data::from("add-workspace"),
    );
    let texts = demo_texts(&workspace, "workspace-rail");
    assert!(texts.iter().any(|t| t == "Team 4"), "{texts:?}");
}

#[test]
fn workspace_rail_keeps_all_header_entries_and_pins_bottom_with_spacer() {
    let source = r#"
local workspace_rail = use "workspace-rail"
return mod { view = function()
  return workspace_rail {
    selected = "acme",
    header = {
      { id = "home", icon = "message-square", tooltip = "DMs" },
      { id = "inbox", icon = "inbox", tooltip = "Inbox" },
    },
    items = {
      { id = "acme", name = "Acme" },
    },
    bottom = {
      { id = "settings", icon = "settings", tooltip = "Settings" },
    },
  }
end }
"#;
    let dir = app(&[("rail_probe", source)]);
    for name in ["avatar", "count-bubble", "workspace-rail"] {
        let path =
            Path::new(env!("CARGO_MANIFEST_DIR")).join(format!("../../app/components/{name}.luau"));
        write(
            dir.path(),
            &format!("components/{name}.luau"),
            &fs::read_to_string(path).unwrap(),
        );
    }
    let workspace = Workspace::open(dir.path(), false);
    let slot = workspace.slot("rail_probe").unwrap();
    assert_eq!(slot.error().map(ToString::to_string), None);
    let view = slot.view().unwrap();
    assert!(has_icon(view, "message-square"));
    assert!(has_icon(view, "inbox"));
    assert!(has_class(view, "workspace-rail-top"));
    assert!(has_class(view, "workspace-rail-divider"));
    let Node::Stack(rail) = view else {
        panic!("expected rail stack");
    };
    assert!(
        rail.children
            .iter()
            .any(|child| matches!(child, Node::Spacer)),
        "expected spacer before footer when rail stretches without height/fill"
    );
}

#[test]
fn channel_row_renders_all_kinds_and_updates_unread_mute_and_call_state() {
    let mut workspace = builtin_workspace();
    let view = demo_view(&workspace, "channel-row");
    for icon in ["hash", "lock", "flag", "messages-square", "headphones"] {
        assert!(has_icon(&view, icon), "expected kind icon {icon}");
    }
    assert!(has_class(&view, "channel-row-live"));
    assert!(has_class(&view, "count-bubble"));
    assert!(has_class(&view, "channel-row-muted"));

    // Opening design-systems clears its 3 mentions.
    send_demo(
        &mut workspace,
        "channel-row",
        Data::map([("open", Data::from("design"))]),
    );
    let texts = demo_texts(&workspace, "channel-row");
    assert!(
        texts.iter().any(|t| t == "Selected: #design-systems"),
        "{texts:?}"
    );
    assert!(!texts.iter().any(|t| t == "3"), "{texts:?}");

    // Right-click context action updates feedback.
    send_demo(
        &mut workspace,
        "channel-row",
        Data::map([("menu", Data::from("security-triage"))]),
    );
    let texts = demo_texts(&workspace, "channel-row");
    assert!(
        texts.iter().any(|t| t == "Right-clicked: #security-triage"),
        "{texts:?}"
    );
}

#[test]
fn dm_row_supports_presence_group_dms_preview_toggle_and_close() {
    let mut workspace = builtin_workspace();
    let view = demo_view(&workspace, "dm-row");
    assert!(has_class(&view, "dm-row-presence-online"));
    assert!(has_class(&view, "dm-row-presence-away"));
    assert!(has_class(&view, "dm-row-presence-dnd"));
    assert!(has_class(&view, "dm-row-presence-offline"));
    assert!(has_class(&view, "avatar-stack"));
    assert!(has_class(&view, "count-bubble"));

    let texts = demo_texts(&workspace, "dm-row");
    assert!(texts.iter().any(|t| t == "Maya Lin"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "🎧"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "2m"), "{texts:?}");

    // Switching to compact mode hides previews and timestamps.
    send_demo(
        &mut workspace,
        "dm-row",
        Data::map([("mode", Data::from("compact"))]),
    );
    let texts = demo_texts(&workspace, "dm-row");
    assert!(!texts.iter().any(|t| t == "2m"), "{texts:?}");

    // Closing Imani removes her row and offers restore.
    send_demo(
        &mut workspace,
        "dm-row",
        Data::map([("close", Data::from("imani"))]),
    );
    let texts = demo_texts(&workspace, "dm-row");
    assert!(!texts.iter().any(|t| t == "Imani Bennett"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "Restore 1 closed"), "{texts:?}");

    send_demo(&mut workspace, "dm-row", Data::from("restore"));
    let texts = demo_texts(&workspace, "dm-row");
    assert!(texts.iter().any(|t| t == "Imani Bennett"), "{texts:?}");
}

#[test]
fn channel_header_edits_topic_toggles_huddle_drawers_and_dm_mode() {
    let mut workspace = builtin_workspace();
    let view = demo_view(&workspace, "channel-header");
    assert!(has_class(&view, "avatar-stack"));
    assert!(has_icon(&view, "star-fill"));
    assert!(has_icon(&view, "pin"));
    assert!(has_icon(&view, "headphones"));
    assert!(has_icon(&view, "search"));

    // Edit topic flow.
    send_demo(&mut workspace, "channel-header", Data::from("edit-topic"));
    send_demo(
        &mut workspace,
        "channel-header",
        Data::map([
            ("msg", Data::from("topic-draft")),
            ("value", Data::from("Ship Q4 tokens")),
        ]),
    );
    send_demo(&mut workspace, "channel-header", Data::from("save-topic"));
    let texts = demo_texts(&workspace, "channel-header");
    assert!(texts.iter().any(|t| t == "Ship Q4 tokens"), "{texts:?}");

    // Huddle toggle.
    send_demo(&mut workspace, "channel-header", Data::from("huddle"));
    let texts = demo_texts(&workspace, "channel-header");
    assert!(texts.iter().any(|t| t == "In huddle"), "{texts:?}");

    // Switch to DM mode shows avatar presence dot.
    send_demo(
        &mut workspace,
        "channel-header",
        Data::map([("mode", Data::from("dm"))]),
    );
    let dm_view = demo_view(&workspace, "channel-header");
    assert!(has_class(&dm_view, "channel-header-presence-online"));
    let texts = demo_texts(&workspace, "channel-header");
    assert!(texts.iter().any(|t| t == "Maya Lin"), "{texts:?}");
}

#[test]
fn channel_browser_searches_filters_joins_leaves_and_switches_layout() {
    let mut workspace = builtin_workspace();
    let texts = demo_texts(&workspace, "channel-browser");
    assert!(texts.iter().any(|t| t == "6 channels"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "38 members"), "{texts:?}");

    // Filter to unjoined ("discover").
    send_demo(
        &mut workspace,
        "channel-browser",
        Data::map([("filter", Data::from("discover"))]),
    );
    let texts = demo_texts(&workspace, "channel-browser");
    assert!(texts.iter().any(|t| t == "3 channels"), "{texts:?}");

    // Search filters further.
    send_demo(
        &mut workspace,
        "channel-browser",
        Data::map([
            ("msg", Data::from("search")),
            ("value", Data::from("security")),
        ]),
    );
    let texts = demo_texts(&workspace, "channel-browser");
    assert!(texts.iter().any(|t| t == "1 channel"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "security-response"), "{texts:?}");

    // Non-matching query renders empty state.
    send_demo(
        &mut workspace,
        "channel-browser",
        Data::map([
            ("msg", Data::from("search")),
            ("value", Data::from("zzzz-nonexistent")),
        ]),
    );
    let texts = demo_texts(&workspace, "channel-browser");
    assert!(
        texts.iter().any(|t| t == "No matching channels"),
        "{texts:?}"
    );

    // Clear search, return to all, join design-systems -> 39 members, switch to cards.
    send_demo(
        &mut workspace,
        "channel-browser",
        Data::from("clear-search"),
    );
    send_demo(
        &mut workspace,
        "channel-browser",
        Data::map([("filter", Data::from("all"))]),
    );
    send_demo(
        &mut workspace,
        "channel-browser",
        Data::map([("join", Data::from("design"))]),
    );
    let texts = demo_texts(&workspace, "channel-browser");
    assert!(texts.iter().any(|t| t == "39 members"), "{texts:?}");

    send_demo(
        &mut workspace,
        "channel-browser",
        Data::map([("layout", Data::from("cards"))]),
    );
    let cards = demo_view(&workspace, "channel-browser");
    assert!(has_class(&cards, "channel-browser-card"));
}
