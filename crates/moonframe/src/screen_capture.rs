//! `app:capture`'s work: the system's crosshair (`screencapture -i`), the
//! PNG it leaves in the image cache, and on macOS the text Apple's Vision
//! reads in it on this machine. One capture at a time; macOS asks for the
//! Screen Recording permission itself the first time.

#[cfg(target_os = "macos")]
mod vision;

use {
    moonframe_core::Captured,
    std::{
        path::{Path, PathBuf},
        sync::atomic::{AtomicBool, Ordering},
        time::{SystemTime, UNIX_EPOCH},
    },
};

/// A capture is under way: the crosshair is up, or its text being read.
static CAPTURING: AtomicBool = AtomicBool::new(false);

/// Holds [`CAPTURING`] for one capture.
pub(crate) struct Turn(());

impl Turn {
    /// The turn to capture, unless one is under way.
    pub(crate) fn take() -> Option<Self> {
        CAPTURING
            .compare_exchange(false, true, Ordering::SeqCst, Ordering::SeqCst)
            .is_ok()
            .then_some(Self(()))
    }
}

impl Drop for Turn {
    fn drop(&mut self) {
        CAPTURING.store(false, Ordering::SeqCst);
    }
}

/// Lets the user pick an area, keeps it in `folder` (made if missing) and,
/// with `text`, reads its words. Blocks until the user is done: run it off
/// the window's thread.
pub(crate) fn capture(folder: &Path, text: bool) -> Captured {
    if !cfg!(target_os = "macos") {
        return Captured::Failed("taking an area of the screen is macOS's alone, so far".into());
    }
    if let Err(error) = std::fs::create_dir_all(folder) {
        return Captured::Failed(format!("cannot keep the picture: {error}"));
    }
    let path = folder.join(name(SystemTime::now()));
    // Interactive, silent, PNG, no window shadow.
    let ran = std::process::Command::new("/usr/sbin/screencapture")
        .args(["-i", "-x", "-o", "-t", "png"])
        .arg(&path)
        .status();
    if let Err(error) = ran {
        return Captured::Failed(format!("cannot start the screen capture: {error}"));
    }
    // Escape leaves no file, and an empty pick an empty one.
    let Some((width, height)) = std::fs::read(&path).ok().and_then(|png| size(&png)) else {
        let _ = std::fs::remove_file(&path);
        return Captured::Cancelled;
    };
    let text = if text {
        Some(read(&path))
    } else {
        None
    };
    match text {
        Some(Err(error)) => Captured::Failed(error),
        text => Captured::Taken {
            path: path.to_string_lossy().into_owned(),
            width,
            height,
            text: text.and_then(Result::ok),
        },
    }
}

/// The words Vision reads in the picture at `path`, a line each.
#[cfg(target_os = "macos")]
fn read(path: &Path) -> Result<String, String> {
    vision::text(path)
}

#[cfg(not(target_os = "macos"))]
fn read(_: &Path) -> Result<String, String> {
    Err("text recognition is macOS's alone, so far".into())
}

/// A picture's name, from when it was taken: none two alike in a session.
fn name(at: SystemTime) -> PathBuf {
    let millis = at
        .duration_since(UNIX_EPOCH)
        .map_or(0, |since| since.as_millis());
    PathBuf::from(format!("capture-{millis}.png"))
}

/// A PNG's width and height, from its header; `None` for anything else.
fn size(png: &[u8]) -> Option<(u32, u32)> {
    const SIGNATURE: &[u8] = b"\x89PNG\r\n\x1a\n";
    if png.len() < 24 || !png.starts_with(SIGNATURE) || &png[12..16] != b"IHDR" {
        return None;
    }
    let number = |at: usize| Some(u32::from_be_bytes(png.get(at..at + 4)?.try_into().ok()?));
    Some((number(16)?, number(20)?)).filter(|(width, height)| *width > 0 && *height > 0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_png_header_says_its_size() {
        let mut png = b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR".to_vec();
        png.extend_from_slice(&640u32.to_be_bytes());
        png.extend_from_slice(&480u32.to_be_bytes());
        assert_eq!(size(&png), Some((640, 480)));
        assert_eq!(size(b"GIF89a"), None);
        assert_eq!(size(&png[..20]), None);
    }

    #[test]
    fn one_capture_at_a_time() {
        let first = Turn::take();
        assert!(first.is_some());
        assert!(Turn::take().is_none());
        drop(first);
        assert!(Turn::take().is_some());
    }

    #[test]
    fn pictures_are_named_by_when() {
        let at = UNIX_EPOCH + std::time::Duration::from_millis(1234);
        assert_eq!(name(at), PathBuf::from("capture-1234.png"));
    }
}
