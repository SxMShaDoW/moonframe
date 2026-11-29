//! The diagram example's editor, through the shell's real view and message
//! paths.

use {super::*, std::collections::BTreeMap};

fn editor() -> (Workspace, tempfile::TempDir) {
    editor_with(BTreeMap::new())
}

fn editor_with(capabilities: BTreeMap<String, bool>) -> (Workspace, tempfile::TempDir) {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../..");
    let profile = tempfile::tempdir().unwrap();
    let roots = crate::Roots::profile(
        root.join("app"),
        [],
        Some(crate::AppLayer {
            path: root.join("examples/diagram"),
            keep: Vec::new(),
        }),
        None,
        profile.path().to_owned(),
    );
    (
        Workspace::open_with_capabilities(roots, false, None, capabilities),
        profile,
    )
}

fn shows(workspace: &Workspace, words: &str) -> bool {
    let slot = workspace.slot("editor").unwrap();
    assert!(slot.error().is_none(), "{:?}", slot.error());
    format!("{:?}", slot.view().unwrap()).contains(words)
}

fn plan(workspace: &mut Workspace, lua: &mlua::Lua) {
    let diagrams = lua
        .load(
            r#"return { diagrams = { { id = "plan", key = "agent/plan.json", from = "agent",
                title = "Plan", revision = 1, highlight = {},
                document = { nodes = { { id = "a", label = "A" } }, edges = {} } } } }"#,
        )
        .eval()
        .unwrap();
    workspace.set_host("diagrams", Data::read(&diagrams).unwrap());
}

/// The `seq` of the export the agent's diagram on show is asked for.
fn export_seq(workspace: &Workspace) -> Option<i64> {
    fn find(node: &Node) -> Option<i64> {
        match node {
            Node::View(view) if view.id == "live" => match view.props.get("export")?.get("seq")? {
                Data::Integer(seq) => Some(*seq),
                _ => None,
            },
            Node::Stack(stack) => stack.children.iter().find_map(find),
            _ => None,
        }
    }
    find(workspace.slot("editor").unwrap().view().unwrap())
}

fn ask_export(workspace: &mut Workspace) -> Option<i64> {
    workspace.send(
        SHELL,
        "editor",
        Data::map([("live", Data::from("agent/plan.json"))]),
    );
    workspace.send(SHELL, "editor", Data::map([("export", Data::from("png"))]));
    export_seq(workspace)
}

#[test]
fn an_export_after_a_reload_takes_a_new_seq() {
    let capabilities = BTreeMap::from([("diagram".to_owned(), true)]);
    let (mut workspace, _profile) = editor_with(capabilities);
    let lua = mlua::Lua::new();
    plan(&mut workspace, &lua);
    assert_eq!(ask_export(&mut workspace), Some(1));
    // The hosted view outlives a reload and has seen `seq` 1 already.
    workspace.reload();
    assert_eq!(ask_export(&mut workspace), Some(2));
}

#[test]
fn leaving_an_agents_diagram_drops_the_export_asked_of_it() {
    let (mut workspace, _profile) = editor();
    let lua = mlua::Lua::new();
    plan(&mut workspace, &lua);
    workspace.send(
        SHELL,
        "editor",
        Data::map([("live", Data::from("agent/plan.json"))]),
    );
    workspace.send(SHELL, "editor", Data::map([("export", Data::from("png"))]));
    // This build draws no diagram, so an export waiting says so.
    let waiting = "this diagram is not drawn by the app";
    assert!(shows(&workspace, waiting));
    // Any edit brings the user's diagram back, without the agent's export.
    workspace.send(SHELL, "editor", Data::from("delete"));
    assert!(!shows(&workspace, waiting));
}
