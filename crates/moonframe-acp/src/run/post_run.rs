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
