use super::*;

#[test]
fn only_a_help_listing_the_option_takes_mcp_servers() {
    let newer = "Options:\n  --name NAME    The name to show\n  --mcp-server JSON\n                 Also give the agent this stdio MCP server\n";
    let older = "Options:\n  --name NAME    The name to show\n  --brief-file FILE\n";
    // Named only in prose, it is not an option.
    let prose = "Options:\n  --mcp-config   Passes --mcp-server values on\n";
    assert!(help_names_mcp_option(newer));
    assert!(!help_names_mcp_option(older));
    assert!(!help_names_mcp_option(prose));
}

#[cfg(unix)]
#[test]
fn the_program_s_own_help_says_whether_it_takes_mcp_servers() {
    use std::os::unix::fs::PermissionsExt;
    let dir = tempfile::tempdir().unwrap();
    let script = |name: &str, body: &str| {
        let path = dir.path().join(name);
        std::fs::write(&path, format!("#!/bin/sh\n{body}\n")).unwrap();
        std::fs::set_permissions(&path, std::fs::Permissions::from_mode(0o755)).unwrap();
        path
    };
    let newer = script("newer", "printf 'Options:\\n  --mcp-server JSON\\n'");
    let older = script("older", "printf 'Options:\\n  --name NAME\\n'");
    let failing = script("failing", "printf '  --mcp-server JSON\\n'; exit 2");
    assert!(takes_mcp_servers(&newer));
    assert!(!takes_mcp_servers(&older));
    assert!(!takes_mcp_servers(&failing));
    assert!(!takes_mcp_servers(&dir.path().join("missing")));
}
