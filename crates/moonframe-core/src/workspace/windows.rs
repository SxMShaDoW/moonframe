//! Window state for mods opened in windows of their own.

use super::*;

impl Workspace {
    /// Shares a mod's own window state with its view and the instances it
    /// draws, and tells those that subscribe to `app/window`. `None` closes
    /// that context, returning them to the main window's state, which they
    /// are told. Like its state, a mod's view is shared wherever it is
    /// mounted.
    pub fn set_mod_window(&mut self, name: &str, window: Option<WindowState>) {
        if name == SHELL || self.mod_windows.get(name).copied() == window {
            return;
        }
        let (owned, value) = match window {
            Some(window) => {
                self.mod_windows.insert(name.to_owned(), window);
                (None, window.data())
            },
            None => {
                // Who drew in it, before it goes: they are in the main
                // window's now.
                let owned: BTreeSet<String> = self
                    .window_subscribers()
                    .into_iter()
                    .filter(|key| self.window_owner(key) == Some(name))
                    .collect();
                self.mod_windows.remove(name);
                (Some(owned), self.window.data())
            },
        };
        let deliveries: VecDeque<_> = self
            .deliveries(&format!("{APP_TOPIC}window"), &value)
            .into_iter()
            .filter(|(_, key, _)| match &owned {
                Some(owned) => owned.contains(key),
                None => self.window_owner(key) == Some(name),
            })
            .collect();
        self.process(deliveries);
        self.settle();
    }

    /// The mod whose own window the module `key` draws in: itself, or the
    /// module that drew it (an instance inherits its owner's window), as
    /// views take `app.window`; `None` in the main window.
    pub(crate) fn window_owner<'a>(&'a self, key: &'a str) -> Option<&'a str> {
        let mut key = key;
        // Owners nest no deeper than instances may.
        for _ in 0..=MAX_INSTANCES {
            if self.mod_windows.contains_key(key) {
                return Some(key);
            }
            key = &self.instances.get(key)?.owner;
        }
        None
    }

    /// The modules that subscribe to `app/window`.
    fn window_subscribers(&self) -> Vec<String> {
        self.deliveries(&format!("{APP_TOPIC}window"), &Data::Nil)
            .into_iter()
            .map(|(_, key, _)| key)
            .collect()
    }
}
