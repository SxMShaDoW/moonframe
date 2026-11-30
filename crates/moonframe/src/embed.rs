//! App folders compiled into the binary, laid out on disk where the layers
//! can read them: the toolbox (the starter's `app/`, whose components,
//! providers and stylesheet every app built on Moonframe stands on) and,
//! when a host embeds it, the host's own app folder.
//!
//! Each is written once per content, to `~/.cache/<name>/<label>/<hash>`,
//! so a new build brings its own files and an unchanged one reuses them.

use {
    crate::{launch::AppSource, paths},
    rust_embed::RustEmbed,
    std::{
        fmt::Write as _,
        fs, io,
        path::{Path, PathBuf},
    },
};

/// The starter's app folder: the bundle's, else `app` in the current
/// folder (running from the repository), else the toolbox.
pub(crate) fn builtin() -> PathBuf {
    if let Some(app) = paths::resources().map(|folder| folder.join("app")) {
        return app;
    }
    let here = PathBuf::from("app");
    if here.join("main.luau").is_file() {
        return here;
    }
    toolbox_folder()
}

/// What an app on the library stands on: the toolbox its bundle ships,
/// else this checkout's `app/` (edits show live), else the copy compiled
/// into the binary, written to the cache.
pub(crate) fn toolbox_folder() -> PathBuf {
    if let Some(toolbox) = paths::resources()
        .map(|folder| folder.join("toolbox"))
        .filter(|toolbox| toolbox.is_dir())
    {
        return toolbox;
    }
    if let Some(source) = toolbox_source() {
        return source;
    }
    toolbox(&paths::cache())
        .inspect_err(|error| tracing::warn!("cannot write the toolbox: {error}"))
        .unwrap_or_else(|_| PathBuf::from("app"))
}

/// An app on the library's own folder: its bundle's, else where `source`
/// says.
pub(crate) fn host_app(source: &AppSource) -> PathBuf {
    if let Some(app) = paths::resources().map(|folder| folder.join("app")) {
        return app;
    }
    match source {
        AppSource::Dir(dir) => dir.clone(),
        AppSource::Embedded(write) => write(&paths::cache()).unwrap_or_else(|error| {
            tracing::warn!("cannot write the app's files: {error}");
            PathBuf::from("app")
        }),
    }
}

/// Declares optional toolbox component groups once so `Toolbox` exclusions
/// and the embedding tests stay in lockstep. Each pattern covers both the
/// component and its gallery demo (`components/**/<name>.luau`).
macro_rules! define_toolbox {
    (
        $(
            $feature:tt => $list:ident: [$($pattern:tt),* $(,)?]
        ),* $(,)?
    ) => {
        $(
            #[cfg(all(test, not(feature = "sealed")))]
            const $list: &[&str] = &[$($pattern),*];
        )*

        /// The starter's app folder: what a host stands on when it runs from
        /// neither a bundle nor a checkout of this repository.
        #[derive(RustEmbed)]
        #[folder = "../../app"]
        #[cfg_attr(feature = "sealed", exclude = "**/*")]
        $(
            $(
                #[cfg_attr(not(feature = $feature), exclude = $pattern)]
            )*
        )*
        #[exclude = "providers/*/target/*"]
        #[exclude = "providers/*/Cargo.lock"]
        #[exclude = ".DS_Store"]
        #[exclude = "*/.DS_Store"]
        pub(crate) struct Toolbox;
    };
}

define_toolbox! {
    "chat-ui-activity" => CHAT_UI_ACTIVITY_EXCLUDES: [
        // keep-sorted start
        "components/**/activity-feed.luau",
        "components/**/channel-details.luau",
        "components/**/search-results.luau",
        // keep-sorted end
    ],
    "chat-ui-composer" => CHAT_UI_COMPOSER_EXCLUDES: [
        // keep-sorted start
        "components/**/chat-composer.luau",
        // keep-sorted end
    ],
    "chat-ui-embeds" => CHAT_UI_EMBEDS_EXCLUDES: [
        // keep-sorted start
        "components/**/audio-clip.luau",
        "components/**/embed-card.luau",
        "components/**/media-grid.luau",
        "components/**/mention-chip.luau",
        "components/**/poll-card.luau",
        // keep-sorted end
    ],
    "chat-ui-messages" => CHAT_UI_MESSAGES_EXCLUDES: [
        // keep-sorted start
        "components/**/date-divider.luau",
        "components/**/jump-to-present.luau",
        "components/**/message-actions.luau",
        "components/**/message-row.luau",
        "components/**/reaction-bar.luau",
        "components/**/system-message.luau",
        "components/**/thread-panel.luau",
        "components/**/thread-summary.luau",
        "components/**/typing-indicator.luau",
        // keep-sorted end
    ],
    "chat-ui-nav" => CHAT_UI_NAV_EXCLUDES: [
        // keep-sorted start
        "components/**/channel-browser.luau",
        "components/**/channel-header.luau",
        "components/**/channel-row.luau",
        "components/**/dm-row.luau",
        "components/**/workspace-rail.luau",
        // keep-sorted end
    ],
    "chat-ui-people" => CHAT_UI_PEOPLE_EXCLUDES: [
        // keep-sorted start
        "components/**/member-list.luau",
        "components/**/member-row.luau",
        "components/**/people-picker.luau",
        "components/**/presence-dot.luau",
        "components/**/profile-card.luau",
        "components/**/self-dock.luau",
        "components/**/status-editor.luau",
        // keep-sorted end
    ],
    "chat-ui-voice" => CHAT_UI_VOICE_EXCLUDES: [
        // keep-sorted start
        "components/**/call-stage.luau",
        "components/**/huddle-bar.luau",
        "components/**/voice-channel-item.luau",
        // keep-sorted end
    ],
}

/// The toolbox's folder in this checkout, when the binary runs where it
/// was built: edits to it then show live.
pub(crate) fn toolbox_source() -> Option<PathBuf> {
    if cfg!(feature = "sealed") {
        return None;
    }
    let source = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../app");
    source
        .join("components")
        .is_dir()
        .then(|| source.canonicalize().unwrap_or(source))
}

/// The interface wasm providers build against. Their crates name it as
/// `../../../wit/provider.wit`, outside the app folder, so it is written
/// there beside the toolbox.
const WIT: &str = include_str!("../../../wit/provider.wit");

/// Writes the toolbox under `cache/toolbox/<hash>`, with the interface its
/// wasm providers build against where they look for it.
pub(crate) fn toolbox(cache: &Path) -> io::Result<PathBuf> {
    let folder = materialize::<Toolbox>(cache, "toolbox")?;
    let wit = cache.join("toolbox/wit/provider.wit");
    if fs::read_to_string(&wit).ok().as_deref() != Some(WIT) {
        if let Some(parent) = wit.parent() {
            fs::create_dir_all(parent)?;
        }
        fs::write(&wit, WIT)?;
    }
    Ok(folder)
}

/// Marks a folder written whole: one without it was cut short, and is
/// written again.
const DONE: &str = ".moonframe-embedded";

/// Writes `E`'s files under `cache/<label>/<hash>`, unless they are there
/// already, and returns that folder.
pub(crate) fn materialize<E: RustEmbed>(cache: &Path, label: &str) -> io::Result<PathBuf> {
    materialize_into::<E>(&cache.join(label))
}

/// Writes `E`'s files under `parent/<hash>`, unless they are there
/// already, and returns that folder.
pub(crate) fn materialize_into<E: RustEmbed>(parent: &Path) -> io::Result<PathBuf> {
    let mut names: Vec<String> = E::iter().map(|name| name.into_owned()).collect();
    names.sort();
    let mut hasher = Fnv::default();
    for name in &names {
        hasher.write(name.as_bytes());
        if let Some(file) = E::get(name) {
            hasher.write(&file.metadata.sha256_hash());
        }
    }
    let folder = parent.join(hasher.hex());
    if folder.join(DONE).is_file() {
        return Ok(folder);
    }
    // Written beside the folder, then moved into place: another process
    // starting at once finds the whole folder or none.
    let partial = parent.join(format!(".{}-{}", hasher.hex(), std::process::id()));
    if partial.exists() {
        fs::remove_dir_all(&partial)?;
    }
    for name in &names {
        let Some(file) = E::get(name) else {
            continue;
        };
        let path = partial.join(safe(name)?);
        if let Some(parent) = path.parent() {
            fs::create_dir_all(parent)?;
        }
        fs::write(&path, &file.data)?;
        #[cfg(unix)]
        if name.ends_with(".sh") {
            use std::os::unix::fs::PermissionsExt as _;
            fs::set_permissions(&path, fs::Permissions::from_mode(0o755))?;
        }
    }
    fs::create_dir_all(&partial)?;
    fs::write(partial.join(DONE), "")?;
    match fs::rename(&partial, &folder) {
        Ok(()) => Ok(folder),
        // Another process put it there first.
        Err(_) if folder.join(DONE).is_file() => {
            let _ = fs::remove_dir_all(&partial);
            Ok(folder)
        },
        Err(error) => Err(error),
    }
}

/// `name` as a relative path that stays inside the folder.
fn safe(name: &str) -> io::Result<PathBuf> {
    let path = Path::new(name);
    let plain = path
        .components()
        .all(|part| matches!(part, std::path::Component::Normal(_)));
    if plain {
        Ok(path.to_owned())
    } else {
        Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            format!("an embedded file outside its folder: {name}"),
        ))
    }
}

/// FNV-1a over 64 bits: enough to tell one build's files from another's.
struct Fnv(u64);

impl Default for Fnv {
    fn default() -> Self {
        Self(0xcbf2_9ce4_8422_2325)
    }
}

impl Fnv {
    fn write(&mut self, bytes: &[u8]) {
        for byte in bytes {
            self.0 ^= u64::from(*byte);
            self.0 = self.0.wrapping_mul(0x0100_0000_01b3);
        }
        // Between fields, so `ab` + `c` differs from `a` + `bc`.
        self.0 ^= 0xff;
        self.0 = self.0.wrapping_mul(0x0100_0000_01b3);
    }

    fn hex(&self) -> String {
        let mut text = String::new();
        let _ = write!(text, "{:016x}", self.0);
        text
    }
}

#[cfg(test)]
#[allow(clippy::unwrap_used, clippy::expect_used)]
mod tests {
    use super::*;

    #[cfg(feature = "sealed")]
    #[test]
    fn sealed_builds_embed_no_fallback_toolbox() {
        assert!(Toolbox::iter().next().is_none());
        assert!(toolbox_source().is_none());
    }

    #[cfg(not(feature = "sealed"))]
    #[test]
    fn the_toolbox_is_written_once_and_whole() {
        let cache = tempfile::tempdir().unwrap();
        let folder = toolbox(cache.path()).unwrap();
        assert!(folder.join("main.luau").is_file());
        // Where the system provider's crate looks for it.
        assert!(
            folder
                .join("providers/system/../../../wit/provider.wit")
                .is_file()
        );
        assert!(folder.join("style.luau").is_file());
        assert!(folder.join("components/button-group.luau").is_file());
        assert!(folder.join("providers/git/provider.toml").is_file());
        assert!(!folder.join("providers/system/target").exists());
        // The same files: the same folder, left as it is.
        let marker = folder.join("components/.kept");
        fs::write(&marker, "").unwrap();
        assert_eq!(
            materialize::<Toolbox>(cache.path(), "toolbox").unwrap(),
            folder
        );
        assert!(marker.is_file());
    }

    #[cfg(not(feature = "sealed"))]
    #[test]
    fn voice_chat_components_follow_chat_ui_voice_feature() {
        let expected = cfg!(feature = "chat-ui-voice");
        if cfg!(feature = "chat-ui") {
            assert!(expected, "chat-ui umbrella must enable chat-ui-voice");
        }
        for pattern in CHAT_UI_VOICE_EXCLUDES {
            let file = pattern
                .strip_prefix("components/**/")
                .expect("expected components/**/ prefix");
            let component = format!("components/{file}");
            let demo = format!("components/demos/{file}");
            assert_eq!(
                Toolbox::get(&component).is_some(),
                expected,
                "{component}: expected embedded={expected}"
            );
            assert_eq!(
                Toolbox::get(&demo).is_some(),
                expected,
                "{demo}: expected embedded={expected}"
            );
        }
    }

    #[cfg(not(feature = "sealed"))]
    #[test]
    fn chat_composer_embedding_follows_chat_ui_composer_feature() {
        let embedded = cfg!(feature = "chat-ui-composer");
        if cfg!(feature = "chat-ui") {
            assert!(embedded, "chat-ui must enable chat-ui-composer");
        }
        let cache = tempfile::tempdir().unwrap();
        let folder = toolbox(cache.path()).unwrap();
        for pattern in CHAT_UI_COMPOSER_EXCLUDES {
            let file = pattern
                .strip_prefix("components/**/")
                .expect("expected components/**/ prefix");
            let component = format!("components/{file}");
            let demo = format!("components/demos/{file}");
            assert_eq!(Toolbox::get(&component).is_some(), embedded);
            assert_eq!(Toolbox::get(&demo).is_some(), embedded);
            assert_eq!(folder.join(&component).is_file(), embedded);
            assert_eq!(folder.join(&demo).is_file(), embedded);
        }
    }

    #[cfg(not(feature = "sealed"))]
    #[test]
    fn chat_ui_nav_components_follow_their_feature() {
        let expected = cfg!(feature = "chat-ui-nav");
        if cfg!(feature = "chat-ui") {
            assert!(expected, "chat-ui umbrella must enable chat-ui-nav");
        }
        for pattern in CHAT_UI_NAV_EXCLUDES {
            let file = pattern
                .strip_prefix("components/**/")
                .expect("expected components/**/ prefix");
            let component = format!("components/{file}");
            let demo = format!("components/demos/{file}");
            assert_eq!(
                Toolbox::get(&component).is_some(),
                expected,
                "{component} embedded state mismatch"
            );
            assert_eq!(
                Toolbox::get(&demo).is_some(),
                expected,
                "{demo} embedded state mismatch"
            );
        }
    }
    #[test]
    fn names_never_leave_the_folder() {
        assert!(safe("mods/a/main.luau").is_ok());
        assert!(safe("../evil").is_err());
        assert!(safe("/etc/passwd").is_err());
    }
    #[cfg(not(feature = "sealed"))]
    #[test]
    fn chat_activity_components_follow_feature_flag() {
        let expected = cfg!(feature = "chat-ui-activity");
        if cfg!(feature = "chat-ui") {
            assert!(expected, "chat-ui must enable chat-ui-activity");
        }
        for pattern in CHAT_UI_ACTIVITY_EXCLUDES {
            let file = pattern
                .strip_prefix("components/**/")
                .expect("expected components/**/ prefix");
            let component = format!("components/{file}");
            let demo = format!("components/demos/{file}");
            assert_eq!(
                Toolbox::get(&component).is_some(),
                expected,
                "{component} embedded state mismatch"
            );
            assert_eq!(
                Toolbox::get(&demo).is_some(),
                expected,
                "{demo} embedded state mismatch"
            );
        }
    }

    #[cfg(not(feature = "sealed"))]
    #[test]
    fn chat_embed_components_follow_chat_ui_embeds_feature() {
        let expected = cfg!(feature = "chat-ui-embeds");
        if cfg!(feature = "chat-ui") {
            assert!(expected, "chat-ui umbrella must enable chat-ui-embeds");
        }
        for pattern in CHAT_UI_EMBEDS_EXCLUDES {
            let file = pattern
                .strip_prefix("components/**/")
                .expect("expected components/**/ prefix");
            let component = format!("components/{file}");
            let demo = format!("components/demos/{file}");
            assert_eq!(
                Toolbox::get(&component).is_some(),
                expected,
                "{component} embedded state mismatch"
            );
            assert_eq!(
                Toolbox::get(&demo).is_some(),
                expected,
                "{demo} embedded state mismatch"
            );
        }
    }

    #[cfg(not(feature = "sealed"))]
    #[test]
    fn chat_ui_messages_components_follow_their_feature_flag() {
        let expected = cfg!(feature = "chat-ui-messages");
        if cfg!(feature = "chat-ui") {
            assert!(expected, "chat-ui umbrella must enable chat-ui-messages");
        }
        for pattern in CHAT_UI_MESSAGES_EXCLUDES {
            let file = pattern
                .strip_prefix("components/**/")
                .expect("expected components/**/ prefix");
            let component = format!("components/{file}");
            let demo = format!("components/demos/{file}");
            assert_eq!(
                Toolbox::get(&component).is_some(),
                expected,
                "{component} embedded state mismatch"
            );
            assert_eq!(
                Toolbox::get(&demo).is_some(),
                expected,
                "{demo} embedded state mismatch"
            );
        }
    }

    #[cfg(not(feature = "sealed"))]
    #[test]
    fn chat_ui_people_components_follow_their_feature_flag() {
        let expected = cfg!(feature = "chat-ui-people");
        if cfg!(feature = "chat-ui") {
            assert!(expected, "chat-ui umbrella must enable chat-ui-people");
        }
        for pattern in CHAT_UI_PEOPLE_EXCLUDES {
            let file = pattern
                .strip_prefix("components/**/")
                .expect("expected components/**/ prefix");
            let component = format!("components/{file}");
            let demo = format!("components/demos/{file}");
            assert_eq!(
                Toolbox::get(&component).is_some(),
                expected,
                "{component} embedded state mismatch"
            );
            assert_eq!(
                Toolbox::get(&demo).is_some(),
                expected,
                "{demo} embedded state mismatch"
            );
        }
    }
}
