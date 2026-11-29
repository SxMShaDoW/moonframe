//! Tests for the chat activity, search & channel details components:
//! `activity-feed`, `search-results`, and `channel-details`.

use super::*;

const REQUIRED_COMPONENTS: &[&str] = &[
    "activity-feed",
    "avatar",
    "channel-details",
    "dropdown",
    "empty-state",
    "file-card",
    "file-icon",
    "icon-button",
    "kbd",
    "loading",
    "menu",
    "pagination",
    "pill",
    "search-field",
    "search-results",
    "segmented",
    "tabs",
];

const CHAT_ACTIVITY_DEMOS: &[&str] = &["activity-feed", "channel-details", "search-results"];

fn chat_workspace(mods: &[(&str, &str)]) -> (tempfile::TempDir, Workspace) {
    let dir = app(mods);
    let components = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../app/components");
    for name in REQUIRED_COMPONENTS {
        let source = fs::read_to_string(components.join(format!("{name}.luau"))).unwrap();
        write(dir.path(), &format!("components/{name}.luau"), &source);
    }
    for name in CHAT_ACTIVITY_DEMOS {
        let source = fs::read_to_string(components.join(format!("demos/{name}.luau"))).unwrap();
        write(
            dir.path(),
            &format!("components/demos/{name}.luau"),
            &source,
        );
    }
    let workspace = Workspace::open(dir.path(), false);
    assert!(
        workspace.problems().is_empty(),
        "workspace problems: {:?}",
        workspace.problems()
    );
    (dir, workspace)
}

fn collect_text(node: &Node, out: &mut Vec<String>) {
    match node {
        Node::Text(text) => out.push(text.text.clone()),
        Node::Button(button) => {
            if !button.label.is_empty() {
                out.push(button.label.clone());
            }
        },
        Node::Badge(badge) => out.push(badge.text.clone()),
        Node::Item(item) => {
            out.push(item.label.clone());
            if let Some(detail) = &item.detail {
                out.push(detail.clone());
            }
        },
        Node::Stack(stack) => {
            for child in &stack.children {
                collect_text(child, out);
            }
        },
        Node::Panel(panel) => {
            if let Some(title) = &panel.title {
                out.push(title.clone());
            }
            for child in &panel.children {
                collect_text(child, out);
            }
        },
        Node::Popover(popover) => {
            for child in &popover.anchor {
                collect_text(child, out);
            }
            if popover.open {
                collect_text(&popover.content, out);
            }
        },
        Node::Overlay(overlay) => {
            if overlay.open {
                collect_text(&overlay.content, out);
            }
        },
        _ => {},
    }
}

fn has_class(node: &Node, target: &str) -> bool {
    let look = match node {
        Node::Stack(stack) => Some(&stack.look),
        Node::Text(text) => Some(&text.look),
        Node::Button(button) => Some(&button.look),
        Node::Badge(badge) => Some(&badge.look),
        Node::Input(input) => Some(&input.look),
        Node::Icon(icon) => Some(&icon.look),
        Node::Popover(popover) => Some(&popover.look),
        Node::Overlay(overlay) => Some(&overlay.look),
        _ => None,
    };
    if look.is_some_and(|l| l.class.iter().any(|class| class == target)) {
        return true;
    }
    match node {
        Node::Stack(stack) => stack.children.iter().any(|child| has_class(child, target)),
        Node::Panel(panel) => panel.children.iter().any(|child| has_class(child, target)),
        Node::Popover(popover) => {
            popover.anchor.iter().any(|child| has_class(child, target))
                || (popover.open && has_class(&popover.content, target))
        },
        Node::Overlay(overlay) => overlay.open && has_class(&overlay.content, target),
        _ => false,
    }
}

fn count_class(node: &Node, target: &str) -> usize {
    let own = match node {
        Node::Stack(stack) => usize::from(stack.look.class.iter().any(|c| c == target)),
        Node::Text(text) => usize::from(text.look.class.iter().any(|c| c == target)),
        Node::Button(button) => usize::from(button.look.class.iter().any(|c| c == target)),
        _ => 0,
    };
    let children = match node {
        Node::Stack(stack) => stack.children.iter().map(|c| count_class(c, target)).sum(),
        Node::Panel(panel) => panel.children.iter().map(|c| count_class(c, target)).sum(),
        Node::Popover(popover) => {
            popover
                .anchor
                .iter()
                .map(|c| count_class(c, target))
                .sum::<usize>()
                + if popover.open {
                    count_class(&popover.content, target)
                } else {
                    0
                }
        },
        Node::Overlay(overlay) => {
            if overlay.open {
                count_class(&overlay.content, target)
            } else {
                0
            }
        },
        _ => 0,
    };
    own + children
}

fn texts_of(node: &Node) -> Vec<String> {
    let mut out = Vec::new();
    collect_text(node, &mut out);
    out
}

fn send_demo(workspace: &mut Workspace, demo: &str, msg: Data) {
    let slot_name = format!("demo:{demo}");
    let action = Action::Send { to: None, msg };
    workspace.dispatch(&slot_name, &action);
    let (_, slot) = workspace.demo(demo).unwrap();
    assert_eq!(slot.error(), None, "{demo} errored after message");
    assert!(
        slot.broken().is_empty(),
        "{demo} drew broken elements: {:?}",
        slot.broken()
    );
}

fn data_map(entries: &[(&str, Data)]) -> Data {
    Data::Map(
        entries
            .iter()
            .map(|(key, value)| ((*key).to_owned(), value.clone()))
            .collect(),
    )
}

#[test]
fn previews_and_demos_render_without_problems() {
    let (_dir, workspace) = chat_workspace(&[]);
    for name in CHAT_ACTIVITY_DEMOS {
        let component = workspace
            .components()
            .iter()
            .find(|component| component.name == *name)
            .unwrap_or_else(|| panic!("missing component {name}"));
        assert!(
            component.preview.is_ok(),
            "{name} preview failed: {:?}",
            component.preview
        );
        let (_, slot) = workspace.demo(name).unwrap();
        assert_eq!(slot.error(), None, "{name} demo error");
        assert!(
            slot.broken().is_empty(),
            "{name} demo broken elements: {:?}",
            slot.broken()
        );
        assert!(slot.view().is_some(), "{name} demo produced no view");
    }
}

#[test]
fn activity_feed_filters_marks_read_dismisses_and_shows_empty_state() {
    let (_dir, mut workspace) = chat_workspace(&[]);

    // Initial state: 5 activity items, 3 unread.
    let view = workspace.demo("activity-feed").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "activity-feed-row"), 5);
    assert_eq!(count_class(view, "activity-feed-dot"), 3);
    let words = texts_of(view);
    assert!(words.iter().any(|t| t == "Activity"));
    assert!(words.iter().any(|t| t == "Mark all read"));
    assert!(words.iter().any(|t| t == "#engineering · Thread"));

    // Filter to Mentions -> 1 row.
    send_demo(
        &mut workspace,
        "activity-feed",
        data_map(&[("filter", Data::from("mentions"))]),
    );
    let view = workspace.demo("activity-feed").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "activity-feed-row"), 1);

    // Filter to Reactions -> 1 row with rocket emoji.
    send_demo(
        &mut workspace,
        "activity-feed",
        data_map(&[("filter", Data::from("reactions"))]),
    );
    let view = workspace.demo("activity-feed").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "activity-feed-row"), 1);
    assert!(texts_of(view).iter().any(|t| t == "🚀"));

    // Jump to item a3 -> marks it read (2 unread left).
    send_demo(
        &mut workspace,
        "activity-feed",
        data_map(&[("jump", Data::from("a3"))]),
    );
    send_demo(
        &mut workspace,
        "activity-feed",
        data_map(&[("filter", Data::from("unread"))]),
    );
    let view = workspace.demo("activity-feed").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "activity-feed-row"), 2);

    // Dismiss item a1 -> 1 unread left.
    send_demo(
        &mut workspace,
        "activity-feed",
        data_map(&[("dismiss", Data::from("a1"))]),
    );
    let view = workspace.demo("activity-feed").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "activity-feed-row"), 1);

    // Mark all read -> Unread tab shows empty-state ("You're all caught up").
    send_demo(&mut workspace, "activity-feed", Data::from("read-all"));
    let view = workspace.demo("activity-feed").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "activity-feed-row"), 0);
    assert!(texts_of(view).iter().any(|t| t == "You're all caught up"));
}

#[test]
fn search_results_highlights_filters_sorts_loads_and_paginates() {
    let (_dir, mut workspace) = chat_workspace(&[]);

    // Initial state: query="rollout", token in:#engineering, limit=2 of 3 matches.
    let view = workspace.demo("search-results").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "search-results-card"), 2);
    assert_eq!(count_class(view, "search-results-token"), 1);
    assert!(has_class(view, "search-results-highlight"));
    let words = texts_of(view);
    assert!(words.iter().any(|t| t == "3 results"));
    assert!(words.iter().any(|t| t == "Load more"));
    assert!(words.iter().any(|t| t == "Jump"));

    // Click Load more -> shows all 3 matching cards in #engineering.
    send_demo(&mut workspace, "search-results", Data::from("load-more"));
    let view = workspace.demo("search-results").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "search-results-card"), 3);

    // Remove the in:#engineering token -> all 5 results match.
    send_demo(
        &mut workspace,
        "search-results",
        data_map(&[("remove_token", Data::from("in:#engineering"))]),
    );
    let view = workspace.demo("search-results").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "search-results-token"), 0);
    assert_eq!(count_class(view, "search-results-card"), 5);
    assert!(texts_of(view).iter().any(|t| t == "5 results"));

    // Add from:@alex and has:file filters -> narrows to 2 results.
    send_demo(
        &mut workspace,
        "search-results",
        data_map(&[("add_filter", Data::from("from:@alex"))]),
    );
    send_demo(
        &mut workspace,
        "search-results",
        data_map(&[("add_filter", Data::from("has:file"))]),
    );
    let view = workspace.demo("search-results").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "search-results-token"), 2);
    assert_eq!(count_class(view, "search-results-card"), 2);

    // Sort by oldest -> Nov 25 card precedes Today card.
    send_demo(
        &mut workspace,
        "search-results",
        data_map(&[("sort", Data::from("oldest"))]),
    );
    let view = workspace.demo("search-results").unwrap().1.view().unwrap();
    let words = texts_of(view);
    let nov = words.iter().position(|t| t.contains("Nov 25")).unwrap();
    let today = words.iter().position(|t| t.contains("Today")).unwrap();
    assert!(nov < today, "expected oldest first: {words:?}");

    // Toggle loading state -> spinner replaces cards.
    send_demo(
        &mut workspace,
        "search-results",
        Data::from("toggle-loading"),
    );
    let view = workspace.demo("search-results").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "search-results-card"), 0);
    assert!(texts_of(view).iter().any(|t| t == "Searching messages…"));

    // Exit loading and set an unmatched query -> empty state.
    send_demo(
        &mut workspace,
        "search-results",
        Data::from("toggle-loading"),
    );
    send_demo(
        &mut workspace,
        "search-results",
        data_map(&[
            ("msg", Data::from("query")),
            ("value", Data::from("zzzz-no-such-term")),
        ]),
    );
    let view = workspace.demo("search-results").unwrap().1.view().unwrap();
    assert!(texts_of(view).iter().any(|t| t == "No matching messages"));

    // Numbered pagination footer works when `page` & `per_page` are set without `load_more`.
    let paged_mod = r##"
local search_results = use "search-results"
return mod { view = function()
	return search_results {
		query = "deploy",
		page = 2,
		per_page = 10,
		total = 42,
		results = {
			{ id = "1", channel = "#ops", date = "Today", author = "Sam", snippet = "Ready to deploy." },
		},
	}
end }
"##;
    let (_dir2, ws2) = chat_workspace(&[("paged", paged_mod)]);
    let view = ws2.slot("paged").unwrap().view().unwrap();
    assert!(has_class(view, "pagination"));
}

#[test]
fn channel_details_tabs_editing_notifications_pinned_files_members_and_custom_slot() {
    let (_dir, mut workspace) = chat_workspace(&[]);

    // About tab: Public badge, topic, description, creator, Starred, Mentions only.
    let view = workspace.demo("channel-details").unwrap().1.view().unwrap();
    let words = texts_of(view);
    assert!(words.iter().any(|t| t == "engineering"));
    assert!(words.iter().any(|t| t == "Public"));
    assert!(words.iter().any(|t| t == "Starred"));
    assert!(words.iter().any(|t| t == "Mentions only"));
    assert!(words.iter().any(|t| t == "Maya Patel"));

    // Edit topic inline and save.
    send_demo(&mut workspace, "channel-details", Data::from("edit-topic"));
    send_demo(
        &mut workspace,
        "channel-details",
        data_map(&[
            ("msg", Data::from("topic-change")),
            ("value", Data::from("Ship v2.5 safely")),
        ]),
    );
    send_demo(&mut workspace, "channel-details", Data::from("save-topic"));
    let view = workspace.demo("channel-details").unwrap().1.view().unwrap();
    assert!(texts_of(view).iter().any(|t| t == "Ship v2.5 safely"));

    // Change notification level to Muted.
    send_demo(
        &mut workspace,
        "channel-details",
        data_map(&[("notifications", Data::from("muted"))]),
    );
    let view = workspace.demo("channel-details").unwrap().1.view().unwrap();
    assert!(texts_of(view).iter().any(|t| t == "Muted"));

    // Pinned tab: 2 pinned messages -> unpin both -> empty state.
    send_demo(
        &mut workspace,
        "channel-details",
        data_map(&[("tab", Data::from("pinned"))]),
    );
    let view = workspace.demo("channel-details").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "channel-details-card"), 2);
    send_demo(
        &mut workspace,
        "channel-details",
        data_map(&[("unpin", Data::from("p1"))]),
    );
    send_demo(
        &mut workspace,
        "channel-details",
        data_map(&[("unpin", Data::from("p2"))]),
    );
    let view = workspace.demo("channel-details").unwrap().1.view().unwrap();
    assert!(texts_of(view).iter().any(|t| t == "No pinned messages"));

    // Files tab: 4 file-cards -> filter by Images -> 1 file-card.
    send_demo(
        &mut workspace,
        "channel-details",
        data_map(&[("tab", Data::from("files"))]),
    );
    let view = workspace.demo("channel-details").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "file-card"), 4);
    send_demo(
        &mut workspace,
        "channel-details",
        data_map(&[("file_type", Data::from("image"))]),
    );
    let view = workspace.demo("channel-details").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "file-card"), 1);
    assert!(texts_of(view).iter().any(|t| t == "dashboard-preview.png"));

    // Members tab: 5 members -> search "priya" -> 1 member; Add people button present.
    send_demo(
        &mut workspace,
        "channel-details",
        data_map(&[("tab", Data::from("members"))]),
    );
    let view = workspace.demo("channel-details").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "channel-details-member"), 5);
    assert!(texts_of(view).iter().any(|t| t == "Add people"));
    send_demo(
        &mut workspace,
        "channel-details",
        data_map(&[
            ("msg", Data::from("member-search")),
            ("value", Data::from("priya")),
        ]),
    );
    let view = workspace.demo("channel-details").unwrap().1.view().unwrap();
    assert_eq!(count_class(view, "channel-details-member"), 1);
    assert!(texts_of(view).iter().any(|t| t == "Priya Shah"));

    // Custom tabs slot renders custom content cleanly.
    let custom_mod = r#"
local channel_details = use "channel-details"
return mod { view = function()
	return channel_details {
		name = "ops",
		kind = "private",
		tab = "integrations",
		tabs = {
			{ id = "about", label = "About" },
			{ id = "integrations", label = "Integrations", content = ui.text "PagerDuty webhook active" },
		},
	}
end }
"#;
    let (_dir2, ws2) = chat_workspace(&[("custom", custom_mod)]);
    let view = ws2.slot("custom").unwrap().view().unwrap();
    let words = texts_of(view);
    assert!(words.iter().any(|t| t == "Private"));
    assert!(words.iter().any(|t| t == "PagerDuty webhook active"));
}
