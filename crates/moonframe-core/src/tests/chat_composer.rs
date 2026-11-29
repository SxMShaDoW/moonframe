//! Tests for the `chat-composer` component and its interactive gallery demo.

use {super::*, crate::Side};

const DEPENDENCIES: &[&str] = &[
    "avatar",
    "chat-composer",
    "dictation",
    "emoji-picker",
    "file-card",
    "file-icon",
    "kbd",
    "menu",
    "search-field",
];

fn copy_components(root: &Path) {
    let dir = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../app/components");
    for name in DEPENDENCIES {
        write(
            root,
            &format!("components/{name}.luau"),
            &fs::read_to_string(dir.join(format!("{name}.luau"))).unwrap(),
        );
    }
}

fn composer_view(props: &str) -> Node {
    let source = format!(
        r#"
local chat_composer = use "chat-composer"
return mod {{
    view = function()
        return chat_composer {{ {props} }}
    end,
}}
"#
    );
    let dir = app(&[("chat", &source)]);
    copy_components(dir.path());
    let workspace = Workspace::open(dir.path(), false);
    assert!(
        workspace.problems().is_empty(),
        "problems: {:?}",
        workspace.problems()
    );
    let slot = workspace.slot("chat").unwrap();
    assert_eq!(slot.error(), None);
    assert!(slot.broken().is_empty(), "broken: {:?}", slot.broken());
    slot.view().unwrap().clone()
}

fn walk(node: &Node, visit: &mut impl FnMut(&Node)) {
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
        Node::List(list) => {
            for child in &list.rows {
                walk(child, visit);
            }
        },
        _ => {},
    }
}

fn texts(node: &Node) -> Vec<String> {
    let mut out = Vec::new();
    walk(node, &mut |n| {
        if let Node::Text(text) = n {
            out.push(text.text.clone());
        }
    });
    out
}

fn first_input(node: &Node) -> crate::Input {
    let mut found = None;
    walk(node, &mut |n| {
        if found.is_none()
            && let Node::Input(input) = n
        {
            found = Some(input.clone());
        }
    });
    found.expect("expected a ui.input in chat-composer")
}

fn stacks_with_class(node: &Node, class: &str) -> Vec<crate::Stack> {
    let mut out = Vec::new();
    walk(node, &mut |n| {
        if let Node::Stack(stack) = n
            && stack.look.class.iter().any(|c| c == class)
        {
            out.push(stack.clone());
        }
    });
    out
}

#[test]
fn renders_reply_and_edit_context_banners_with_cancel_actions() {
    let view = composer_view(
        r#"
        id = "msg",
        value = "Working on it",
        reply_to = { author = "Sam", preview = "Can you check CI?", cancel = "cancel-reply" },
        editing = { cancel = "cancel-edit" },
    "#,
    );
    let all_text = texts(&view);
    assert!(
        all_text.iter().any(|t| t == "Replying to @Sam"),
        "{all_text:?}"
    );
    assert!(
        all_text.iter().any(|t| t == "Can you check CI?"),
        "{all_text:?}"
    );
    assert!(
        all_text.iter().any(|t| t == "Editing message"),
        "{all_text:?}"
    );

    let cancels = stacks_with_class(&view, "chat-composer-context-cancel");
    assert_eq!(cancels.len(), 2);
    assert_eq!(
        cancels[0].action,
        Some(Action::Send {
            to: None,
            msg: Data::from("cancel-reply"),
        })
    );
    assert_eq!(
        cancels[1].action,
        Some(Action::Send {
            to: None,
            msg: Data::from("cancel-edit"),
        })
    );

    // Already-prefixed handles are not doubled.
    let prefixed = composer_view(r#"reply_to = { author = "@Sam", cancel = "x" }"#);
    assert!(texts(&prefixed).iter().any(|t| t == "Replying to @Sam"));
}

#[test]
fn formatting_toolbar_toggles_and_targets_app_edit() {
    let hidden = composer_view(r#"id = "box", formatting = false"#);
    assert!(stacks_with_class(&hidden, "chat-composer-format").is_empty());

    let shown = composer_view(r#"id = "box", formatting = true"#);
    let bars = stacks_with_class(&shown, "chat-composer-format");
    assert_eq!(bars.len(), 1);
    let tools = stacks_with_class(&Node::Stack(bars[0].clone()), "chat-composer-tool");
    assert_eq!(tools.len(), 9, "expected all 9 formatting buttons");
    for tool in &tools {
        let Some(Action::Send { to, msg }) = &tool.action else {
            panic!("expected formatting tool action: {tool:?}");
        };
        assert_eq!(to.as_deref(), Some("app:edit"));
        assert_eq!(msg.get("field").and_then(Data::as_str), Some("box"));
        assert!(
            msg.get("wrap").is_some() || msg.get("lines").is_some(),
            "expected wrap or lines in {msg:?}"
        );
    }

    // Custom `format` routes edits through the drawing mod instead of `app:edit`.
    let custom = composer_view(r#"id = "box", formatting = true, format = "fmt""#);
    let bar = &stacks_with_class(&custom, "chat-composer-format")[0];
    let first = &stacks_with_class(&Node::Stack(bar.clone()), "chat-composer-tool")[0];
    let Some(Action::Send { to, msg }) = &first.action else {
        panic!("expected custom format action");
    };
    assert_eq!(*to, None);
    assert_eq!(msg.get("fmt").and_then(Data::as_str), Some("bold"));
    assert_eq!(
        msg.get("edit")
            .and_then(|e| e.get("field"))
            .and_then(Data::as_str),
        Some("box")
    );
}

#[test]
fn autocomplete_supports_mentions_channels_emoji_and_commands() {
    // 1. `@` mentions + `@here` / `@channel`, anchored above (`Side::Top`).
    let mention = composer_view(
        r#"
        id = "c",
        value = "Hi @he",
        caret = 6,
        dismiss = "close-ac",
        people = { { id = "sarah", name = "Sarah Chen", detail = "Design", status = "done" } },
    "#,
    );
    let Node::Popover(popover) = &mention else {
        panic!("expected outer autocomplete popover");
    };
    assert!(popover.open);
    assert_eq!(popover.side, Side::Top);
    assert!(popover.anchor_clicks);
    let popover_text = texts(&popover.content);
    assert!(
        popover_text.iter().any(|t| t == "People"),
        "{popover_text:?}"
    );
    assert!(popover_text.iter().any(|t| t == "here"), "{popover_text:?}");
    let input = first_input(&mention);
    assert!(
        input.submit.is_none(),
        "Enter picks while autocomplete is open"
    );
    assert_eq!(input.keys.len(), 5, "up/down/enter/tab/escape");
    let up_msg = input
        .keys
        .iter()
        .find(|(chord, _)| chord.key == "up")
        .map(|(_, msg)| msg)
        .expect("up key");
    assert_eq!(up_msg.get("index").and_then(Data::as_i64), Some(1));
    assert_eq!(up_msg.get("count").and_then(Data::as_i64), Some(1));
    let down_msg = input
        .keys
        .iter()
        .find(|(chord, _)| chord.key == "down")
        .map(|(_, msg)| msg)
        .expect("down key");
    assert_eq!(down_msg.get("index").and_then(Data::as_i64), Some(1));
    assert_eq!(down_msg.get("count").and_then(Data::as_i64), Some(1));
    let enter_msg = input
        .keys
        .iter()
        .find(|(chord, _)| chord.key == "enter")
        .map(|(_, msg)| msg)
        .expect("enter key");
    assert_eq!(
        enter_msg.get("autocomplete").and_then(Data::as_str),
        Some("choose")
    );
    assert_eq!(enter_msg.get("trigger").and_then(Data::as_str), Some("@"));
    let edit = enter_msg.get("edit").expect("edit payload");
    assert_eq!(edit.get("field").and_then(Data::as_str), Some("c"));
    assert_eq!(edit.get("insert").and_then(Data::as_str), Some("@here "));
    assert_eq!(edit.get("back").and_then(Data::as_i64), Some(3));
    assert_eq!(edit.get("at").and_then(Data::as_i64), Some(6));
    assert_eq!(edit.get("expect").and_then(Data::as_str), Some("@he"));

    // Email addresses do not open mention autocomplete.
    let email = composer_view(r#"value = "sam@he", caret = 6, people = { { name = "Henry" } }"#);
    let Node::Popover(email_pop) = &email else {
        panic!("expected popover");
    };
    assert!(!email_pop.open);

    // 2. `#` channels.
    let channel = composer_view(
        r#"
        id = "c",
        value = "See #inc",
        caret = 8,
        channels = {
            { id = "general", name = "general" },
            { id = "incidents", name = "incidents", detail = "On-call", private = true },
        },
    "#,
    );
    let Node::Popover(ch_pop) = &channel else {
        panic!("expected popover");
    };
    assert!(ch_pop.open);
    let ch_text = texts(&ch_pop.content);
    assert!(ch_text.iter().any(|t| t == "Channels"));
    assert!(ch_text.iter().any(|t| t == "incidents"));

    // 3. `:` emoji shortcodes (and ignores timestamps like `12:30`).
    let emoji = composer_view(
        r#"
        id = "c",
        value = "Ship it :ro",
        caret = 11,
        emoji = { { code = "rocket", emoji = "🚀", label = "launch" } },
    "#,
    );
    let Node::Popover(em_pop) = &emoji else {
        panic!("expected popover");
    };
    assert!(em_pop.open);
    let em_text = texts(&em_pop.content);
    assert!(em_text.iter().any(|t| t == "Emoji"));
    assert!(em_text.iter().any(|t| t == ":rocket:"));
    assert!(em_text.iter().any(|t| t == "🚀"));

    let clock =
        composer_view(r#"value = "At 12:3", caret = 7, emoji = { { code = "3", emoji = "3️⃣" } }"#);
    let Node::Popover(clock_pop) = &clock else {
        panic!("expected popover");
    };
    assert!(!clock_pop.open);

    // 4. `/` slash commands only at the start of the draft.
    let cmd = composer_view(
        r#"
        id = "c",
        value = "/po",
        caret = 3,
        commands = { { id = "poll", name = "poll", detail = "Create poll", icon = "chart-column" } },
    "#,
    );
    let Node::Popover(cmd_pop) = &cmd else {
        panic!("expected popover");
    };
    assert!(cmd_pop.open);
    let cmd_text = texts(&cmd_pop.content);
    assert!(cmd_text.iter().any(|t| t == "Commands"));
    assert!(cmd_text.iter().any(|t| t == "/poll"));

    let mid_slash = composer_view(
        r#"value = "foo /po", caret = 7, commands = { { id = "poll", name = "poll" } }"#,
    );
    let Node::Popover(mid_pop) = &mid_slash else {
        panic!("expected popover");
    };
    assert!(!mid_pop.open);

    // `dismissed = true` suppresses the popover.
    let dismissed = composer_view(
        r#"value = "/po", caret = 3, dismissed = true, commands = { { id = "poll", name = "poll" } }"#,
    );
    let Node::Popover(dis_pop) = &dismissed else {
        panic!("expected popover");
    };
    assert!(!dis_pop.open);
}

#[test]
fn send_state_attachments_char_limit_and_disabled_reason() {
    // Empty draft + no attachments disables Send and suppresses submit.
    let empty = composer_view(r#"value = "   ", send = "send", submit = "send""#);
    let send_btn = &stacks_with_class(&empty, "chat-composer-send")[0];
    assert_eq!(send_btn.action, None);
    assert!(first_input(&empty).submit.is_none());

    // Attachments alone enable Send and render file cards with progress/remove.
    let with_files = composer_view(
        r#"
        value = "",
        send = "send",
        submit = "send",
        remove_attachment = "rm",
        attachments = {
            { id = "a", name = "spec.pdf", detail = "PDF · 1 MB" },
            { id = "b", name = "shot.png", progress = 0.5 },
        },
    "#,
    );
    let send_btn = &stacks_with_class(&with_files, "chat-composer-send")[0];
    assert_eq!(
        send_btn.action,
        Some(Action::Send {
            to: None,
            msg: Data::from("send"),
        })
    );
    assert!(first_input(&with_files).submit.is_some());
    let file_text = texts(&with_files);
    assert!(file_text.iter().any(|t| t == "spec.pdf"));
    assert!(file_text.iter().any(|t| t == "50%"));

    // Over character limit disables Send.
    let over = composer_view(r#"value = "abcdef", max_length = 4, send = "send""#);
    let send_btn = &stacks_with_class(&over, "chat-composer-send")[0];
    assert_eq!(send_btn.action, None);
    assert!(texts(&over).iter().any(|t| t == "6/4"));

    // Disabled with reason shows notice, disables input, and disables actions.
    let locked = composer_view(
        r#"
        value = "hello",
        disabled = true,
        reason = "Slow mode · wait 10s",
        formatting = true,
        send = "send",
        attach = "attach",
    "#,
    );
    assert!(first_input(&locked).disabled);
    assert!(texts(&locked).iter().any(|t| t == "Slow mode · wait 10s"));
    assert_eq!(
        stacks_with_class(&locked, "chat-composer-send")[0].action,
        None
    );
}

#[test]
fn gallery_demo_runs_and_handles_messages() {
    let dir = app(&[]);
    copy_components(dir.path());
    write(
        dir.path(),
        "components/demos/chat-composer.luau",
        include_str!("../../../../app/components/demos/chat-composer.luau"),
    );
    let mut workspace = Workspace::open(dir.path(), false);
    assert!(
        workspace.problems().is_empty(),
        "problems: {:?}",
        workspace.problems()
    );
    let (_, slot) = workspace.demo("chat-composer").expect("chat-composer demo");
    assert_eq!(slot.error(), None);
    assert!(slot.broken().is_empty(), "broken: {:?}", slot.broken());

    let send_demo = |workspace: &mut Workspace, msg: Data| {
        let action = Action::Send { to: None, msg };
        assert_eq!(workspace.dispatch("demo:chat-composer", &action), None);
        let (_, slot) = workspace.demo("chat-composer").unwrap();
        assert_eq!(slot.error(), None);
        assert!(slot.broken().is_empty(), "broken: {:?}", slot.broken());
    };

    // Toggle formatting off and back on.
    send_demo(&mut workspace, Data::from("toggle-format"));
    send_demo(&mut workspace, Data::from("toggle-format"));
    // Trigger autocomplete via quick button and verify bounded arrow navigation.
    send_demo(
        &mut workspace,
        Data::Map([("trigger".into(), Data::from("@"))].into()),
    );
    send_demo(
        &mut workspace,
        Data::Map(
            [
                ("autocomplete".into(), Data::from("down")),
                ("index".into(), Data::Integer(6)),
                ("count".into(), Data::Integer(6)),
            ]
            .into(),
        ),
    );
    // Pasting a screenshot (present in both `files` and `image.path`) adds one attachment.
    let before_cards = {
        let (_, slot) = workspace.demo("chat-composer").unwrap();
        stacks_with_class(slot.view().unwrap(), "file-card").len()
    };
    send_demo(
        &mut workspace,
        Data::Map(
            [
                ("msg".into(), Data::from("paste")),
                (
                    "files".into(),
                    Data::List(vec![Data::from("/tmp/shot.png")]),
                ),
                (
                    "image".into(),
                    Data::Map(
                        [
                            ("path".into(), Data::from("/tmp/shot.png")),
                            ("width".into(), Data::Integer(800)),
                            ("height".into(), Data::Integer(600)),
                        ]
                        .into(),
                    ),
                ),
            ]
            .into(),
        ),
    );
    let after_cards = {
        let (_, slot) = workspace.demo("chat-composer").unwrap();
        stacks_with_class(slot.view().unwrap(), "file-card").len()
    };
    assert_eq!(after_cards, before_cards + 1);
    // Cycle lock modes (open -> slow -> readonly -> open).
    send_demo(&mut workspace, Data::from("cycle-lock"));
    send_demo(&mut workspace, Data::from("cycle-lock"));
    send_demo(&mut workspace, Data::from("cycle-lock"));
    // Send the initial draft.
    send_demo(&mut workspace, Data::from("send"));
}
