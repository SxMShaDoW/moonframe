use super::*;

const PEOPLE_COMPONENTS: &[&str] = &[
    // keep-sorted start
    "member-list",
    "member-row",
    "people-picker",
    "presence-dot",
    "profile-card",
    "self-dock",
    "status-editor",
    // keep-sorted end
];

fn app_root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../app")
}

fn open_app() -> Workspace {
    Workspace::open(app_root().as_path(), false)
}

fn open_probe(source: &str) -> Workspace {
    let dir = app(&[("probe", source)]);
    let roots = crate::Roots::profile(
        app_root(),
        [],
        Some(crate::AppLayer {
            path: dir.path().to_owned(),
            keep: Vec::new(),
        }),
        None,
        dir.path().join("profile"),
    );
    Workspace::open_with(roots, false, None)
}

fn has_class(node: &Node, class: &str) -> bool {
    match node {
        Node::Stack(stack) => {
            stack.look.class.iter().any(|c| c == class)
                || stack.children.iter().any(|child| has_class(child, class))
        },
        Node::Text(text) => text.look.class.iter().any(|c| c == class),
        Node::Badge(badge) => badge.look.class.iter().any(|c| c == class),
        Node::Icon(icon) => icon.look.class.iter().any(|c| c == class),
        Node::Input(input) => input.look.class.iter().any(|c| c == class),
        Node::Popover(popover) => {
            popover.look.class.iter().any(|c| c == class)
                || popover.anchor.iter().any(|child| has_class(child, class))
                || (popover.open && has_class(&popover.content, class))
        },
        _ => false,
    }
}

fn contains_text(node: &Node, needle: &str) -> bool {
    match node {
        Node::Text(text) => text.text.contains(needle),
        Node::Badge(badge) => badge.text.contains(needle),
        Node::Button(button) => button.label.contains(needle),
        Node::Stack(stack) => stack
            .children
            .iter()
            .any(|child| contains_text(child, needle)),
        Node::Popover(popover) => {
            popover
                .anchor
                .iter()
                .any(|child| contains_text(child, needle))
                || (popover.open && contains_text(&popover.content, needle))
        },
        _ => false,
    }
}

fn has_input(node: &Node, id: &str) -> bool {
    match node {
        Node::Input(input) => input.id.as_deref() == Some(id),
        Node::Stack(stack) => stack.children.iter().any(|child| has_input(child, id)),
        Node::Popover(popover) => {
            popover.anchor.iter().any(|child| has_input(child, id))
                || (popover.open && has_input(&popover.content, id))
        },
        _ => false,
    }
}

fn has_tooltip(node: &Node, needle: &str) -> bool {
    match node {
        Node::Stack(stack) => {
            stack.extras.tooltip.as_deref() == Some(needle)
                || stack
                    .children
                    .iter()
                    .any(|child| has_tooltip(child, needle))
        },
        Node::Button(button) => button.extras.tooltip.as_deref() == Some(needle),
        Node::Popover(popover) => {
            popover
                .anchor
                .iter()
                .any(|child| has_tooltip(child, needle))
                || (popover.open && has_tooltip(&popover.content, needle))
        },
        _ => false,
    }
}

#[test]
fn all_people_components_and_demos_build_cleanly() {
    let workspace = open_app();
    for name in PEOPLE_COMPONENTS {
        let component = workspace
            .components()
            .iter()
            .find(|c| c.name == *name)
            .unwrap_or_else(|| panic!("missing component {name}"));
        assert!(
            component.preview.is_ok(),
            "{name} preview failed: {:?}",
            component.preview
        );
        let demo = component
            .demo
            .as_ref()
            .unwrap_or_else(|| panic!("missing demo for {name}"));
        assert!(
            demo.path.is_some(),
            "{name} should have a dedicated demo file"
        );

        let (demo_key, slot) = workspace
            .demo(name)
            .unwrap_or_else(|| panic!("demo slot missing for {name}"));
        assert_eq!(demo_key, format!("demo:{name}"));
        assert_eq!(slot.error().map(ToString::to_string), None, "{name}");
        assert!(slot.broken().is_empty(), "{name}: {:?}", slot.broken());
        assert!(slot.view().is_some(), "{name} rendered no view");
    }
}

#[test]
fn presence_dot_supports_all_statuses_rings_chips_and_custom_status() {
    let workspace = open_probe(
        r#"
local presence_dot = use "presence-dot"
return mod { view = function()
  return ui.column {
    presence_dot { status = "online", size = "small", ring = true },
    presence_dot { status = "away", size = "normal" },
    presence_dot { status = "idle", size = "normal" },
    presence_dot { status = "dnd", size = "large" },
    presence_dot { status = "offline" },
    presence_dot { status = "invisible", chip = true },
    presence_dot { status = "in-call", chip = true },
    presence_dot { status = "presenting", chip = true },
    presence_dot { status = "online", chip = true, emoji = "🎧", text = "Focus time" },
    presence_dot { status = "away", label = "Stepped out" },
  }
end }
"#,
    );
    let slot = workspace.slot("probe").unwrap();
    assert_eq!(slot.error().map(ToString::to_string), None);
    assert!(slot.broken().is_empty(), "{:?}", slot.broken());
    let view = slot.view().unwrap();
    for class in [
        "presence-dot-online",
        "presence-dot-away",
        "presence-dot-dnd",
        "presence-dot-dnd-bar",
        "presence-dot-offline",
        "presence-dot-in-call",
        "presence-dot-presenting",
        "presence-dot-ring",
        "presence-dot-chip",
    ] {
        assert!(has_class(view, class), "missing class {class}");
    }
    for text in [
        "Invisible",
        "In a call",
        "Presenting",
        "🎧",
        "Focus time",
        "Stepped out",
    ] {
        assert!(contains_text(view, text), "missing text {text}");
    }
}

#[test]
fn member_row_composes_avatar_presence_badge_subtext_and_actions() {
    let workspace = open_probe(
        r##"
local member_row = use "member-row"
return mod { view = function()
  return ui.column {
    member_row {
      name = "Maya Lin", status = "online", color = "#8b7cf6",
      badge = "Admin", emoji = "🎨", status_text = "Design tokens",
      selected = true, msg = "pick-maya", context = "ctx-maya",
      actions = { ui.button { "DM", small = true, msg = "dm-maya" } },
    },
    member_row {
      name = "Daniel Reyes", status = "offline", handle = "@dreyes",
    },
  }
end }
"##,
    );
    let slot = workspace.slot("probe").unwrap();
    assert_eq!(slot.error().map(ToString::to_string), None);
    assert!(slot.broken().is_empty(), "{:?}", slot.broken());
    let view = slot.view().unwrap();
    assert!(has_class(view, "avatar"));
    assert!(has_class(view, "presence-dot-online"));
    assert!(has_class(view, "member-row-offline"));
    for text in ["Maya Lin", "Admin", "🎨", "Design tokens", "DM", "@dreyes"] {
        assert!(contains_text(view, text), "missing text {text}");
    }
}

#[test]
fn member_list_groups_filters_collapses_and_invites() {
    let mut workspace = open_app();
    let (_, slot) = workspace.demo("member-list").unwrap();
    let view = slot.view().unwrap();
    assert!(contains_text(view, "ADMINS — 2"));
    assert!(contains_text(view, "Maya Lin"));
    assert!(contains_text(view, "Invite people"));

    // Collapse the Admins section.
    workspace.dispatch("demo:member-list", &Action::Send {
        to: None,
        msg: Data::map([("toggle", Data::from("admins"))]),
    });
    let (_, slot) = workspace.demo("member-list").unwrap();
    let view = slot.view().unwrap();
    assert!(!contains_text(view, "Maya Lin"));
    assert!(contains_text(view, "Sam Okafor"));

    // Filtering overrides collapse and narrows to matching members.
    workspace.dispatch("demo:member-list", &Action::Send {
        to: None,
        msg: Data::map([
            ("msg", Data::from("search")),
            ("value", Data::from("priya")),
        ]),
    });
    let (_, slot) = workspace.demo("member-list").unwrap();
    let view = slot.view().unwrap();
    assert!(contains_text(view, "Priya Patel"));
    assert!(!contains_text(view, "Sam Okafor"));

    // Switch to Online / Offline automatic grouping.
    workspace.dispatch("demo:member-list", &Action::Send {
        to: None,
        msg: Data::from("clear-search"),
    });
    workspace.dispatch("demo:member-list", &Action::Send {
        to: None,
        msg: Data::map([("mode", Data::from("status"))]),
    });
    let (_, slot) = workspace.demo("member-list").unwrap();
    let view = slot.view().unwrap();
    assert!(contains_text(view, "ONLINE — 6"));
    assert!(contains_text(view, "OFFLINE — 2"));
}

#[test]
fn profile_card_renders_banner_roles_meta_actions_and_quick_message() {
    let workspace = open_probe(
        r##"
local profile_card = use "profile-card"
return mod { view = function()
  return profile_card {
    name = "Maya Lin", handle = "@maya", pronouns = "she/her",
    title = "Staff Designer", department = "Platform",
    bio = "Building expressive UI systems.",
    status = "online", status_emoji = "🎧", status_text = "Focus time",
    local_time = "10:42 AM local time", location = "San Francisco, CA",
    banner_color = "#6366f1",
    roles = { { label = "Core Maintainer", color = "#8b7cf6" }, "Design" },
    message_msg = "dm", call_msg = "call", profile_msg = "inspect",
    quick_message = true, input_id = "quick-dm",
  }
end }
"##,
    );
    let slot = workspace.slot("probe").unwrap();
    assert_eq!(slot.error().map(ToString::to_string), None);
    assert!(slot.broken().is_empty(), "{:?}", slot.broken());
    let view = slot.view().unwrap();
    assert!(has_class(view, "profile-card-banner"));
    assert!(has_class(view, "profile-card-role"));
    assert!(has_input(view, "quick-dm"));
    for text in [
        "Maya Lin",
        "@maya",
        "she/her",
        "Staff Designer · Platform",
        "Focus time",
        "10:42 AM local time",
        "Core Maintainer",
        "Design",
        "Message",
        "Call",
        "View profile",
    ] {
        assert!(contains_text(view, text), "missing text {text}");
    }
}

#[test]
fn self_dock_and_status_editor_update_presence_and_audio_controls() {
    let mut workspace = open_app();
    let (_, slot) = workspace.demo("self-dock").unwrap();
    let view = slot.view().unwrap();
    assert!(contains_text(view, "Alex Rivera"));
    assert!(contains_text(view, "Focus mode"));
    assert!(has_tooltip(view, "Mute"));
    assert!(has_tooltip(view, "Deafen"));

    // Toggle mute and open the status editor popover.
    workspace.dispatch("demo:self-dock", &Action::Send {
        to: None,
        msg: Data::from("toggle-mute"),
    });
    workspace.dispatch("demo:self-dock", &Action::Send {
        to: None,
        msg: Data::from("toggle-status"),
    });
    let (_, slot) = workspace.demo("self-dock").unwrap();
    let view = slot.view().unwrap();
    assert!(has_tooltip(view, "Unmute"));
    assert!(contains_text(view, "Do Not Disturb"));
    assert!(contains_text(view, "Don't clear"));

    // Switch presence to DND and apply a preset chip.
    workspace.dispatch("demo:self-dock", &Action::Send {
        to: None,
        msg: Data::map([("presence", Data::from("dnd"))]),
    });
    workspace.dispatch("demo:self-dock", &Action::Send {
        to: None,
        msg: Data::map([(
            "preset",
            Data::map([
                ("emoji", Data::from("📅")),
                ("text", Data::from("In a meeting")),
                ("expires", Data::from("1h")),
            ]),
        )]),
    });
    let (_, slot) = workspace.demo("self-dock").unwrap();
    let view = slot.view().unwrap();
    assert!(has_class(view, "presence-dot-dnd"));
    assert!(contains_text(view, "In a meeting"));
}

#[test]
fn people_picker_adds_removes_and_enforces_max_count() {
    let mut workspace = open_app();
    let (_, slot) = workspace.demo("people-picker").unwrap();
    let view = slot.view().unwrap();
    assert!(contains_text(view, "2 selected"));
    assert!(contains_text(view, "Maya Lin"));
    assert!(contains_text(view, "Design Team"));
    assert!(has_class(view, "people-picker-group-icon"));

    // Turn on the max-3 limit and pick a third person.
    workspace.dispatch("demo:people-picker", &Action::Send {
        to: None,
        msg: Data::from("toggle-limit"),
    });
    workspace.dispatch("demo:people-picker", &Action::Send {
        to: None,
        msg: Data::map([("pick", Data::from("sam"))]),
    });
    let (_, slot) = workspace.demo("people-picker").unwrap();
    let view = slot.view().unwrap();
    assert!(contains_text(view, "3/3"));
    assert!(contains_text(view, "Maximum of 3 selected"));

    // Attempting to pick a 4th person is ignored while at limit.
    workspace.dispatch("demo:people-picker", &Action::Send {
        to: None,
        msg: Data::map([("pick", Data::from("priya"))]),
    });
    let (_, slot) = workspace.demo("people-picker").unwrap();
    let view = slot.view().unwrap();
    assert!(contains_text(view, "3/3"));

    // Removing a chip drops the count back to 2/3.
    workspace.dispatch("demo:people-picker", &Action::Send {
        to: None,
        msg: Data::map([("remove", Data::from("sam"))]),
    });
    let (_, slot) = workspace.demo("people-picker").unwrap();
    let view = slot.view().unwrap();
    assert!(contains_text(view, "2/3"));
}

#[test]
fn member_list_allows_expanding_precollapsed_groups_and_merges_case_variants() {
    let workspace = open_probe(
        r#"
local member_list = use "member-list"
return mod { view = function()
  return ui.row {
    member_list {
      groups = {
        { id = "admins", title = "Admins", collapsed = true, members = { { id = "maya", name = "Maya Lin", status = "online" } } },
        { id = "guests", title = "Guests", collapsed = true, members = { { id = "alex", name = "Alex Rivera", status = "away" } } },
      },
      collapsed = { admins = false },
    },
    member_list {
      members = {
        { id = "a", name = "One", status = "online", group = "Admins" },
        { id = "b", name = "Two", status = "online", group = "admins" },
      },
    },
  }
end }
"#,
    );
    let slot = workspace.slot("probe").unwrap();
    assert_eq!(slot.error().map(ToString::to_string), None);
    assert!(slot.broken().is_empty(), "{:?}", slot.broken());
    let view = slot.view().unwrap();
    // Explicit `collapsed = { admins = false }` overrides `group.collapsed = true`.
    assert!(contains_text(view, "Maya Lin"));
    // Unset map entry still respects `group.collapsed = true`.
    assert!(!contains_text(view, "Alex Rivera"));
    // Case-insensitive group names combine into a single section with count 2.
    assert!(contains_text(view, "ADMINS — 2"));
    assert!(contains_text(view, "One"));
    assert!(contains_text(view, "Two"));
}

#[test]
fn demos_handle_wrapped_input_submit_and_navigation_keys() {
    let mut workspace = open_app();

    // Pressing Enter in status-editor demo sends `{ msg = "save", value = ... }`.
    workspace.dispatch("demo:status-editor", &Action::Send {
        to: None,
        msg: Data::map([
            ("msg", Data::from("save")),
            ("value", Data::from("In sprint planning")),
        ]),
    });
    let (_, slot) = workspace.demo("status-editor").unwrap();
    let view = slot.view().unwrap();
    assert!(contains_text(view, "In sprint planning"));
    assert!(contains_text(view, "Saved: online"));

    // Pressing Enter in self-dock's status-editor closes the popover and saves.
    workspace.dispatch("demo:self-dock", &Action::Send {
        to: None,
        msg: Data::from("toggle-status"),
    });
    workspace.dispatch("demo:self-dock", &Action::Send {
        to: None,
        msg: Data::map([
            ("msg", Data::from("save-status")),
            ("value", Data::from("Lunch break")),
        ]),
    });
    let (_, slot) = workspace.demo("self-dock").unwrap();
    let view = slot.view().unwrap();
    assert!(contains_text(view, "Lunch break"));
    assert!(contains_text(view, "Status saved (online)"));
    assert!(!contains_text(view, "Do Not Disturb"));

    // Wrapped arrow keys in people-picker demo move the highlighted row and update scroll_to.
    workspace.dispatch("demo:people-picker", &Action::Send {
        to: None,
        msg: Data::map([("msg", Data::from("down")), ("value", Data::from(""))]),
    });
    let (_, slot) = workspace.demo("people-picker").unwrap();
    let view = slot.view().unwrap();
    fn find_scroll_to(node: &Node) -> Option<crate::ScrollTo> {
        match node {
            Node::Stack(stack) => stack
                .scroll_to
                .clone()
                .or_else(|| stack.children.iter().find_map(find_scroll_to)),
            Node::Popover(popover) => {
                if popover.open {
                    find_scroll_to(&popover.content)
                } else {
                    None
                }
            },
            _ => None,
        }
    }
    assert_eq!(find_scroll_to(view), Some(crate::ScrollTo::Child(2)));
}

#[test]
fn profile_card_banner_image_fills_card_width_and_banner_height() {
    let workspace = open_probe(
        r#"
local profile_card = use "profile-card"
return mod { view = function()
  return profile_card {
    name = "Maya Lin",
    banner_src = "banner.png",
    banner_height = 80,
    width = 340,
  }
end }
"#,
    );
    let slot = workspace.slot("probe").unwrap();
    assert_eq!(slot.error().map(ToString::to_string), None);
    assert!(slot.broken().is_empty(), "{:?}", slot.broken());
    fn find_image_size(node: &Node) -> Option<(Option<f32>, Option<f32>)> {
        match node {
            Node::Image(img) => Some((img.width, img.height)),
            Node::Stack(stack) => stack.children.iter().find_map(find_image_size),
            _ => None,
        }
    }
    assert_eq!(
        find_image_size(slot.view().unwrap()),
        Some((Some(340.0), Some(80.0)))
    );
}
