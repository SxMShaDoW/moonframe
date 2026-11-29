//! The diagram example's editor, through the shell's real view and message
//! paths.

use super::*;

fn editor() -> (Workspace, tempfile::TempDir) {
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
    (Workspace::open_with(roots, false, None), profile)
}

fn shows(workspace: &Workspace, words: &str) -> bool {
    let slot = workspace.slot("editor").unwrap();
    assert!(slot.error().is_none(), "{:?}", slot.error());
    format!("{:?}", slot.view().unwrap()).contains(words)
}

#[test]
fn leaving_an_agents_diagram_drops_the_export_asked_of_it() {
    let (mut workspace, _profile) = editor();
    let lua = mlua::Lua::new();
    let diagrams = lua
        .load(
            r#"return { diagrams = { { id = "plan", key = "agent/plan.json", from = "agent",
                title = "Plan", revision = 1, highlight = {},
                document = { nodes = { { id = "a", label = "A" } }, edges = {} } } } }"#,
        )
        .eval()
        .unwrap();
    workspace.set_host("diagrams", Data::read(&diagrams).unwrap());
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
