//! macOS's pointer, screens and drag pasteboard, and its Hot Corners.

#![allow(
    unsafe_code,
    reason = "AppKit's drag pasteboard name is an extern static, and a GPUI window's view a raw pointer"
)]

use {
    super::{Frame, MARGIN, Pointer, Sample},
    gpui_kit::Window,
    moonframe_core::ScreenCorner,
    objc2::{MainThreadMarker, rc::Retained},
    objc2_app_kit::{NSEvent, NSPasteboard, NSPasteboardNameDrag, NSScreen, NSView, NSWindow},
    objc2_foundation::{NSPoint, NSRect},
    raw_window_handle::RawWindowHandle,
    std::time::Instant,
};

fn frame(rect: NSRect) -> Frame {
    Frame {
        x: rect.origin.x,
        y: rect.origin.y,
        width: rect.size.width,
        height: rect.size.height,
    }
}

/// Moves `window`, at its size, into `corner` of the visible part of the
/// screen whose frame is `screen`.
pub(super) fn move_to(window: &Window, screen: Frame, corner: ScreenCorner) {
    let (Some(main), Some(native)) = (MainThreadMarker::new(), native(window)) else {
        return;
    };
    let Some(target) = NSScreen::screens(main)
        .iter()
        .find(|found| frame(found.frame()) == screen)
    else {
        return;
    };
    let visible = target.visibleFrame();
    let size = native.frame().size;
    let margin = f64::from(MARGIN);
    // `y` goes up: the top is the visible frame's far edge.
    let x = if corner.left() {
        visible.origin.x + margin
    } else {
        visible.origin.x + visible.size.width - size.width - margin
    };
    let y = if corner.top() {
        visible.origin.y + visible.size.height - size.height - margin
    } else {
        visible.origin.y + margin
    };
    native.setFrameOrigin(NSPoint::new(x, y));
}

/// The AppKit window of a GPUI window.
fn native(window: &Window) -> Option<Retained<NSWindow>> {
    // Window has an inherent `window_handle` of its own.
    let handle = raw_window_handle::HasWindowHandle::window_handle(window).ok()?;
    let RawWindowHandle::AppKit(handle) = handle.as_raw() else {
        return None;
    };
    // SAFETY: the handle holds the window's live view, read on the main
    // thread, where this runs.
    let view = unsafe { handle.ns_view.cast::<NSView>().as_ref() };
    view.window()
}

pub(super) fn sample(pointer: &mut Pointer) -> Option<Sample> {
    let main = MainThreadMarker::new()?;
    let location = NSEvent::mouseLocation();
    let pressed = NSEvent::pressedMouseButtons() & 1 == 1;
    // SAFETY: AppKit's own pasteboard name.
    let drag = NSPasteboard::pasteboardWithName(unsafe { NSPasteboardNameDrag }).changeCount();
    let screens = NSScreen::screens(main)
        .iter()
        .map(|screen| frame(screen.frame()))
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
