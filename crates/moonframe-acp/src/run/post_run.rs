//! Post-run verification and undo lifecycle for a finished ACP run.

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(crate) enum UndoState {
    Ready,
    Undoing,
    Undone,
}

/// Explicit post-run lifecycle replacing independent kept/changed/checking/undone/undoing flags.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub(crate) enum PostRun {
    Unkept,
    Kept {
        changed: bool,
        checking: bool,
        undo: UndoState,
    },
}

impl PostRun {
    pub(crate) fn is_kept(self) -> bool {
        matches!(self, Self::Kept { .. })
    }

    pub(crate) fn changed(self) -> bool {
        matches!(self, Self::Kept { changed: true, .. })
    }

    pub(crate) fn checking(self) -> bool {
        matches!(self, Self::Kept { checking: true, .. })
    }

    pub(crate) fn undone(self) -> bool {
        matches!(self, Self::Kept {
            undo: UndoState::Undone,
            ..
        })
    }

    pub(crate) fn claim_undo(&mut self) -> bool {
        if let Self::Kept {
            changed: true,
            undo,
            ..
        } = self
            && *undo == UndoState::Ready
        {
            *undo = UndoState::Undoing;
            return true;
        }
        false
    }

    pub(crate) fn set_undone(&mut self) {
        if let Self::Kept { undo, .. } = self {
            *undo = UndoState::Undone;
        }
    }

    pub(crate) fn cancel_undo(&mut self) {
        if let Self::Kept { undo, .. } = self
            && *undo == UndoState::Undoing
        {
            *undo = UndoState::Ready;
        }
    }

    pub(crate) fn set_checking(&mut self, value: bool) {
        if let Self::Kept { checking, .. } = self {
            *checking = value;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn post_run_undo_claim_enforces_single_execution_across_all_transitions() {
        let mut state = PostRun::Unkept;
        assert!(!state.is_kept());
        assert!(!state.claim_undo());

        // Kept without changes cannot be undone.
        state = PostRun::Kept {
            changed: false,
            checking: false,
            undo: UndoState::Ready,
        };
        assert!(!state.claim_undo());

        // Kept with changes: first claim wins, second fails until cancel_undo.
        state = PostRun::Kept {
            changed: true,
            checking: true,
            undo: UndoState::Ready,
        };
        assert!(state.claim_undo());
        assert!(!state.claim_undo(), "concurrent second claim must fail");
        assert!(!state.undone());

        // Failed undo releases the claim so user can retry.
        state.cancel_undo();
        assert!(state.claim_undo());

        // Completed undo is terminal: neither claim_undo nor cancel_undo can reopen it.
        state.set_undone();
        assert!(state.undone());
        assert!(!state.claim_undo());
        state.cancel_undo();
        assert!(state.undone());
        assert!(!state.claim_undo());
    }
}
