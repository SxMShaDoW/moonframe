//! macOS's pointer, screens and drag pasteboard, and its Hot Corners.

#![allow(
    unsafe_code,
    reason = "AppKit's drag pasteboard name is an extern static"
)]

use {
    super::{Frame, Pointer, Sample},
    moonframe_core::ScreenCorner,
    objc2::MainThreadMarker,
    objc2_app_kit::{NSEvent, NSPasteboard, NSPasteboardNameDrag, NSScreen},
    std::time::Instant,
};

pub(super) fn sample(pointer: &mut Pointer) -> Option<Sample> {
    let main = MainThreadMarker::new()?;
    let location = NSEvent::mouseLocation();
    let pressed = NSEvent::pressedMouseButtons() & 1 == 1;
    // SAFETY: AppKit's own pasteboard name.
    let drag = NSPasteboard::pasteboardWithName(unsafe { NSPasteboardNameDrag }).changeCount();
    let screens = NSScreen::screens(main)
        .iter()
        .map(|screen| {
            let frame = screen.frame();
            Frame {
                x: frame.origin.x,
                y: frame.origin.y,
                width: frame.size.width,
                height: frame.size.height,
            }
        })
        .collect();
    Some(Sample {
        pointer: (location.x, location.y),
        screens,
        pressed,
        dragging: pointer.dragging(pressed, drag),
        at: Instant::now(),
    })
}

/// The corners with a Hot Corner action (`wvous-<corner>-corner` in the
/// Dock's settings; 0 and 1 are none).
pub(super) fn hot_corners() -> Vec<ScreenCorner> {
    [
        ("tl", ScreenCorner::TopLeft),
        ("tr", ScreenCorner::TopRight),
        ("bl", ScreenCorner::BottomLeft),
        ("br", ScreenCorner::BottomRight),
    ]
    .into_iter()
    .filter(|(key, _)| {
        std::process::Command::new("/usr/bin/defaults")
            .args(["read", "com.apple.dock", &format!("wvous-{key}-corner")])
            .output()
            .ok()
            .filter(|read| read.status.success())
            .and_then(|read| {
                String::from_utf8_lossy(&read.stdout)
                    .trim()
                    .parse::<i64>()
                    .ok()
            })
            .is_some_and(|action| action > 1)
    })
    .map(|(_, corner)| corner)
    .collect()
}
