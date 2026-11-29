//! Unit tests for the Category 5 chat embeds & rich media components:
//! `embed-card`, `media-grid`, `audio-clip`, `poll-card`, and `mention-chip`.

use super::*;

fn app_root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../app")
}

/// Runs a probe mod against a lightweight layer holding only our chat embed
/// components and their dependencies, so unit tests run in milliseconds.
fn render_with_components(source: &str) -> Node {
    const COMPONENTS: &[&str] = &[
        "audio-clip",
        "avatar",
        "avatar-stack",
        "embed-card",
        "media-grid",
        "mention-chip",
        "poll-card",
    ];
    let dir = app(&[("probe", source)]);
    let app_components = app_root().join("components");
    for name in COMPONENTS {
        let src = fs::read_to_string(app_components.join(format!("{name}.luau"))).unwrap();
        write(dir.path(), &format!("components/{name}.luau"), &src);
    }
    let workspace = Workspace::open(dir.path(), false);
    let slot = workspace.slot("probe").unwrap();
    assert_eq!(slot.error().map(ToString::to_string), None);
    assert!(
        slot.broken().is_empty(),
        "broken nodes: {:?}",
        slot.broken()
    );
    slot.view().unwrap().clone()
}

fn walk<'a>(node: &'a Node, f: &mut impl FnMut(&'a Node)) {
    f(node);
    match node {
        Node::Stack(stack) => {
            for child in &stack.children {
                walk(child, f);
            }
        },
        Node::Panel(panel) => {
            for child in &panel.actions {
                walk(child, f);
            }
            for child in &panel.children {
                walk(child, f);
            }
        },
        Node::Popover(popover) => {
            for child in &popover.anchor {
                walk(child, f);
            }
            walk(&popover.content, f);
        },
        Node::Overlay(overlay) => walk(&overlay.content, f),
        _ => {},
    }
}

fn collect_texts(node: &Node) -> Vec<String> {
    let mut out = Vec::new();
    walk(node, &mut |n| {
        if let Node::Text(text) = n {
            out.push(text.text.clone());
        }
    });
    out
}

fn count_class(node: &Node, class: &str) -> usize {
    let mut count = 0;
    walk(node, &mut |n| {
        let look = match n {
            Node::Stack(s) => Some(&s.look),
            Node::Text(t) => Some(&t.look),
            Node::Image(i) => Some(&i.look),
            Node::Icon(i) => Some(&i.look),
            Node::Badge(b) => Some(&b.look),
            Node::Button(b) => Some(&b.look),
            _ => None,
        };
        if let Some(look) = look
            && look.class.iter().any(|c| c == class)
        {
            count += 1;
        }
    });
    count
}

#[test]
fn all_chat_embed_components_and_demos_load_cleanly() {
    let mut workspace = Workspace::open(app_root(), false);
    const NAMES: &[&str] = &[
        "audio-clip",
        "embed-card",
        "media-grid",
        "mention-chip",
        "poll-card",
    ];
    for name in NAMES {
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
        assert!(component.demo.is_some(), "{name} missing demo");
        let (demo_name, slot) = workspace
            .demo(name)
            .unwrap_or_else(|| panic!("missing demo:{name}"));
        assert_eq!(demo_name, format!("demo:{name}"));
        assert_eq!(
            slot.error().map(ToString::to_string),
            None,
            "demo:{name} errored"
        );
        assert!(
            slot.broken().is_empty(),
            "demo:{name} broken: {:?}",
            slot.broken()
        );
    }

    // Drive representative demo messages to ensure their `update` paths stay clean.
    let interactions: &[(&str, Data)] = &[
        ("demo:embed-card", Data::from("dismiss")),
        ("demo:embed-card", Data::from("restore")),
        ("demo:embed-card", Data::from("approve")),
        ("demo:media-grid", Data::map([("select", Data::from("6"))])),
        (
            "demo:media-grid",
            Data::map([
                ("msg", Data::from("toggle-spoiler")),
                ("index", Data::Integer(3)),
            ]),
        ),
        (
            "demo:media-grid",
            Data::map([
                ("msg", Data::from("open-media")),
                ("index", Data::Integer(1)),
            ]),
        ),
        ("demo:media-grid", Data::from("close-lightbox")),
        ("demo:audio-clip", Data::from("toggle")),
        ("demo:audio-clip", Data::from("transcript")),
        (
            "demo:audio-clip",
            Data::map([("action", Data::from("speed")), ("speed", Data::from(1.5))]),
        ),
        (
            "demo:audio-clip",
            Data::map([("msg", Data::from("seek")), ("value", Data::from(0.75))]),
        ),
        ("demo:poll-card", Data::map([("vote", Data::from("room"))])),
        ("demo:poll-card", Data::from("toggle-results")),
        ("demo:poll-card", Data::from("end-poll")),
        ("demo:poll-card", Data::from("reopen")),
        (
            "demo:mention-chip",
            Data::map([("pick", Data::from("User: @maya"))]),
        ),
    ];
    for (target, msg) in interactions {
        let action = Action::Send {
            to: None,
            msg: msg.clone(),
        };
        assert_eq!(workspace.dispatch(target, &action), None);
        let name = target.strip_prefix("demo:").unwrap();
        let (_, slot) = workspace.demo(name).unwrap();
        assert_eq!(slot.error().map(ToString::to_string), None);
        assert!(slot.broken().is_empty(), "{target}: {:?}", slot.broken());
    }
}

#[test]
fn embed_card_renders_accent_fields_media_dismiss_and_actions() {
    let view = render_with_components(
        r##"
local embed_card = use "embed-card"
return mod { view = function()
  return embed_card {
    color = "#10b981",
    site = { name = "GitHub", icon = "github" },
    author = { name = "Elena Vance" },
    title = "Ship embeds",
    url = "https://example.com/pr/1",
    description = "First paragraph.\n\nSecond paragraph.",
    thumbnail = "demos/scan.jpg",
    image = "demos/scan.jpg",
    fields = {
      { name = "A", value = "1", inline = true },
      { name = "B", value = "2", inline = true },
      { name = "C", value = "3", inline = true },
      { name = "D", value = "4", inline = true },
      { name = "Notes", value = "Full width" },
    },
    footer = "repo/name",
    timestamp = "2m ago",
    dismiss = "hide-embed",
    to = "feed",
    ui.button { "Open", small = true, msg = "open" },
  }
end }
"##,
    );

    let texts = collect_texts(&view);
    for expected in [
        "GitHub",
        "Elena Vance",
        "Ship embeds",
        "First paragraph.",
        "Second paragraph.",
        "Notes",
        "Full width",
        "repo/name · 2m ago",
    ] {
        assert!(
            texts.iter().any(|t| t == expected),
            "missing `{expected}` in {texts:?}"
        );
    }
    // 3 consecutive inline fields in row 1 + 1 inline field in row 2 = 2 inline rows.
    assert_eq!(count_class(&view, "embed-card-field-row"), 2);
    assert_eq!(count_class(&view, "embed-card-field"), 5);
    assert_eq!(count_class(&view, "embed-card-thumb"), 1);
    assert_eq!(count_class(&view, "embed-card-image"), 1);
    assert_eq!(count_class(&view, "embed-card-dismiss"), 1);

    // Check title click sends { url = ... } to `feed` and dismiss sends "hide-embed" to `feed`.
    let mut saw_title_action = false;
    let mut saw_dismiss_action = false;
    let mut saw_button = false;
    walk(&view, &mut |n| match n {
        Node::Stack(s) if s.look.class.iter().any(|c| c == "embed-card-title-link") => {
            if let Some(Action::Send { to, msg }) = &s.action {
                assert_eq!(to.as_deref(), Some("feed"));
                assert_eq!(
                    msg.get("url").and_then(Data::as_str),
                    Some("https://example.com/pr/1")
                );
                saw_title_action = true;
            }
        },
        Node::Stack(s) if s.look.class.iter().any(|c| c == "embed-card-dismiss") => {
            if let Some(Action::Send { to, msg }) = &s.action {
                assert_eq!(to.as_deref(), Some("feed"));
                assert_eq!(msg.as_str(), Some("hide-embed"));
                saw_dismiss_action = true;
            }
        },
        Node::Button(b) if b.label == "Open" => saw_button = true,
        _ => {},
    });
    assert!(saw_title_action, "expected clickable title action");
    assert!(saw_dismiss_action, "expected dismiss action");
    assert!(saw_button, "expected positional child button");
}

#[test]
fn media_grid_adapts_layout_video_spoilers_and_overflow() {
    // 1, 2, 3, 4 items render that exact number of tiles; 6 items render 4 tiles + "+2".
    for (count, expected_tiles, expected_overflow) in [
        (1, 1, None),
        (2, 2, None),
        (3, 3, None),
        (4, 4, None),
        (6, 4, Some("+2")),
    ] {
        let mut items = String::from("{");
        for i in 1..=count {
            items.push_str(&format!(
                "{{ src = \"demos/scan.jpg\", alt = \"Item {i}\" }},"
            ));
        }
        items.push('}');
        let view = render_with_components(&format!(
            r#"
local media_grid = use "media-grid"
return mod {{ view = function()
  return media_grid {{ items = {items}, msg = "open" }}
end }}
"#
        ));
        assert_eq!(
            count_class(&view, "media-grid-tile"),
            expected_tiles,
            "count={count}"
        );
        let texts = collect_texts(&view);
        match expected_overflow {
            Some(label) => assert!(texts.iter().any(|t| t == label), "{texts:?}"),
            None => assert_eq!(count_class(&view, "media-grid-overflow"), 0),
        }
    }

    // Compact single-item preview (`height < 140`) must clamp safely without error.
    let compact = render_with_components(
        r#"
local media_grid = use "media-grid"
return mod { view = function()
  return media_grid {
    width = 240,
    height = 100,
    items = { { src = "demos/scan.jpg", alt = "Compact" } },
  }
end }
"#,
    );
    assert_eq!(count_class(&compact, "media-grid-tile"), 1);

    // Video badge + duration chip + spoiler veil vs revealed spoiler.
    let view = render_with_components(
        r#"
local media_grid = use "media-grid"
return mod { view = function()
  return media_grid {
    items = {
      { src = "demos/scan.jpg", kind = "video", duration = "1:42" },
      { src = "demos/scan.jpg", spoiler = true },
      { src = "demos/scan.jpg", spoiler = true, revealed = true },
    },
    msg = "open-media",
    reveal = "toggle-spoiler",
  }
end }
"#,
    );
    assert_eq!(count_class(&view, "media-grid-play"), 1);
    assert_eq!(count_class(&view, "media-grid-duration"), 1);
    assert_eq!(count_class(&view, "media-grid-veil"), 1);
    assert_eq!(count_class(&view, "media-grid-rehide"), 1);
    let texts = collect_texts(&view);
    assert!(texts.iter().any(|t| t == "1:42"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "SPOILER"), "{texts:?}");

    // Demo lightbox must exclude unrevealed spoilers until revealed.
    let mut workspace = Workspace::open(app_root(), false);
    let open_first = Action::Send {
        to: None,
        msg: Data::map([
            ("msg", Data::from("open-media")),
            ("index", Data::Integer(1)),
        ]),
    };
    assert_eq!(workspace.dispatch("demo:media-grid", &open_first), None);
    let (_, slot) = workspace.demo("media-grid").unwrap();
    let texts = collect_texts(slot.view().unwrap());
    assert!(
        texts.iter().any(|t| t == "1 of 2"),
        "unrevealed spoiler should be excluded from lightbox: {texts:?}"
    );
    let reveal_third = Action::Send {
        to: None,
        msg: Data::map([
            ("msg", Data::from("toggle-spoiler")),
            ("index", Data::Integer(3)),
        ]),
    };
    assert_eq!(workspace.dispatch("demo:media-grid", &reveal_third), None);
    let (_, slot) = workspace.demo("media-grid").unwrap();
    let texts = collect_texts(slot.view().unwrap());
    assert!(
        texts.iter().any(|t| t == "1 of 3"),
        "revealed spoiler should appear in lightbox: {texts:?}"
    );
}

#[test]
fn audio_clip_renders_waveform_progress_seek_speed_and_transcript() {
    let view = render_with_components(
        r#"
local audio_clip = use "audio-clip"
return mod { view = function()
  return audio_clip {
    peaks = { 0.2, 0.5, 0.8, 1.0, 0.6, 0.4, 0.3, 0.7, 0.9, 0.5 },
    progress = 0.5,
    duration = 74,
    playing = true,
    speed = 1.5,
    transcript = "Sample transcript body.",
    transcript_open = true,
    toggle = "toggle-play",
    seek = "seek-clip",
    speed_msg = { action = "speed" },
    transcript_msg = "toggle-transcript",
  }
end }
"#,
    );

    // 10 peaks at progress 0.5 -> first 5 bars played, last 5 unplayed.
    assert_eq!(count_class(&view, "audio-clip-bar-played"), 5);
    assert_eq!(count_class(&view, "audio-clip-bar"), 5);
    assert_eq!(count_class(&view, "audio-clip-transcript"), 1);

    let texts = collect_texts(&view);
    assert!(texts.iter().any(|t| t == "0:37 / 1:14"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "1.5x"), "{texts:?}");
    assert!(
        texts.iter().any(|t| t == "Sample transcript body."),
        "{texts:?}"
    );

    let mut saw_seek_range = false;
    let mut saw_next_speed = false;
    walk(&view, &mut |n| {
        if let Node::Stack(s) = n {
            if s.look.class.iter().any(|c| c == "audio-clip-wave")
                && let Some(pointer) = &s.pointer
                && let Some(range) = &pointer.range
            {
                assert_eq!(range.min, 0.0);
                assert_eq!(range.max, 1.0);
                saw_seek_range = true;
            }
            if s.look.class.iter().any(|c| c == "audio-clip-speed")
                && let Some(Action::Send { msg, .. }) = &s.action
            {
                assert_eq!(msg.get("action").and_then(Data::as_str), Some("speed"));
                assert_eq!(msg.get("speed").and_then(Data::as_f64), Some(2.0));
                saw_next_speed = true;
            }
        }
    });
    assert!(
        saw_seek_range,
        "expected interactive pointer range on waveform"
    );
    assert!(
        saw_next_speed,
        "expected speed cycle message to carry next speed 2.0"
    );
}

#[test]
fn poll_card_renders_bars_indicators_anonymity_and_closed_state() {
    let open_view = render_with_components(
        r#"
local poll_card = use "poll-card"
return mod { view = function()
  return poll_card {
    question = "Pick a day",
    multiple = true,
    remaining = "2h left",
    options = {
      { id = "thu", label = "Thursday", votes = 3, voted = true, voters = { { name = "Ada" } } },
      { id = "fri", label = "Friday", votes = 1, voted = false, voters = { { name = "Bob" } } },
    },
    toggle_results = "toggle-results",
    end_poll = "end-poll",
  }
end }
"#,
    );
    let texts = collect_texts(&open_view);
    assert!(texts.iter().any(|t| t == "Pick a day"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "Select multiple"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "75%"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "25%"), "{texts:?}");
    assert!(texts.iter().any(|t| t == "4 votes · 2h left"), "{texts:?}");
    assert_eq!(count_class(&open_view, "poll-card-check"), 2);
    assert_eq!(count_class(&open_view, "avatar-stack"), 2);
    assert_eq!(count_class(&open_view, "poll-card-fill-voted"), 1);
    assert_eq!(count_class(&open_view, "poll-card-fill"), 1);
    let mut saw_hide_button = false;
    walk(&open_view, &mut |n| {
        if let Node::Button(b) = n
            && b.label == "Hide results"
        {
            saw_hide_button = true;
        }
    });
    assert!(
        saw_hide_button,
        "expected Hide results button while results are visible"
    );

    // Explicit `show_results = false` hides results even when the user has voted.
    let hidden_view = render_with_components(
        r#"
local poll_card = use "poll-card"
return mod { view = function()
  return poll_card {
    question = "Pick a day",
    show_results = false,
    options = {
      { id = "thu", label = "Thursday", votes = 3, voted = true, voters = { { name = "Ada" } } },
      { id = "fri", label = "Friday", votes = 1, voted = false },
    },
    toggle_results = "toggle-results",
  }
end }
"#,
    );
    assert_eq!(count_class(&hidden_view, "poll-card-fill-voted"), 0);
    assert_eq!(count_class(&hidden_view, "poll-card-fill"), 0);
    assert_eq!(count_class(&hidden_view, "avatar-stack"), 0);
    let hidden_texts = collect_texts(&hidden_view);
    assert!(!hidden_texts.iter().any(|t| t == "75%"), "{hidden_texts:?}");
    let mut saw_show_button = false;
    walk(&hidden_view, &mut |n| {
        if let Node::Button(b) = n
            && b.label == "Show results"
        {
            saw_show_button = true;
        }
    });
    assert!(
        saw_show_button,
        "expected Show results button while results are explicitly hidden"
    );

    // Anonymous + closed poll hides avatar stacks, shows Closed badge, disables option actions.
    let closed_view = render_with_components(
        r#"
local poll_card = use "poll-card"
return mod { view = function()
  return poll_card {
    question = "Anonymous vote",
    anonymous = true,
    closed = true,
    options = {
      { id = "a", label = "Yes", votes = 5, voters = { { name = "Ada" } } },
      { id = "b", label = "No", votes = 0 },
    },
  }
end }
"#,
    );
    assert_eq!(count_class(&closed_view, "avatar-stack"), 0);
    assert_eq!(count_class(&closed_view, "poll-card-radio"), 2);
    let closed_texts = collect_texts(&closed_view);
    assert!(
        closed_texts.iter().any(|t| t == "Select one · Anonymous"),
        "{closed_texts:?}"
    );
    assert!(
        closed_texts.iter().any(|t| t == "5 votes · Poll closed"),
        "{closed_texts:?}"
    );
    let mut saw_closed_badge = false;
    let mut option_clickable = false;
    walk(&closed_view, &mut |n| match n {
        Node::Badge(b) if b.text == "Closed" => saw_closed_badge = true,
        Node::Stack(s)
            if s.look.class.iter().any(|c| c == "poll-card-option") && s.action.is_some() =>
        {
            option_clickable = true;
        },
        _ => {},
    });
    assert!(saw_closed_badge, "expected Closed badge");
    assert!(
        !option_clickable,
        "closed poll options must not be clickable"
    );
}

#[test]
fn mention_chip_supports_all_kinds_prefixes_and_self_highlight() {
    let view = render_with_components(
        r##"
local mention_chip = use "mention-chip"
return mod { view = function()
  return ui.row {
    mention_chip { kind = "user", label = "elena", highlight = true, msg = "u1", tooltip = "Elena", to = "chat" },
    mention_chip { kind = "user", label = "@already", avatar = "demos/scan.jpg" },
    mention_chip { kind = "channel", label = "general" },
    mention_chip { kind = "broadcast", label = "here" },
    mention_chip { kind = "link", label = "#ops · 14:20" },
  }
end }
"##,
    );

    let texts = collect_texts(&view);
    for expected in ["@elena", "@already", "#general", "@here", "#ops · 14:20"] {
        assert!(
            texts.iter().any(|t| t == expected),
            "missing `{expected}` in {texts:?}"
        );
    }
    assert_eq!(count_class(&view, "mention-chip"), 5);
    assert_eq!(count_class(&view, "mention-chip-highlight"), 1);
    assert_eq!(count_class(&view, "mention-chip-channel"), 1);
    assert_eq!(count_class(&view, "mention-chip-broadcast"), 1);
    assert_eq!(count_class(&view, "mention-chip-link"), 1);
    assert_eq!(count_class(&view, "mention-chip-avatar"), 1);

    let mut saw_target = false;
    walk(&view, &mut |n| {
        if let Node::Stack(s) = n
            && s.look.class.iter().any(|c| c == "mention-chip-highlight")
            && let Some(Action::Send { to, msg }) = &s.action
        {
            assert_eq!(to.as_deref(), Some("chat"));
            assert_eq!(msg.as_str(), Some("u1"));
            assert_eq!(s.extras.tooltip.as_deref(), Some("Elena"));
            saw_target = true;
        }
    });
    assert!(
        saw_target,
        "expected highlighted mention action and tooltip"
    );
}
