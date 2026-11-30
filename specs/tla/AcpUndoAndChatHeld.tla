---- MODULE AcpUndoAndChatHeld ----
EXTENDS Naturals

\* Models fixed ACP PostRun::claim_undo() + Chat settle_with_held(gone).
VARIABLES
    undoState, undoExecutions, userUndoPhase, verifyDone,
    cmdInPending, cmdInHeld, callerToldFailed, cmdExecutedOnAgent

vars == <<undoState, undoExecutions, userUndoPhase, verifyDone,
          cmdInPending, cmdInHeld, callerToldFailed, cmdExecutedOnAgent>>

TypeOK ==
    /\ undoState \in {"Ready", "Undoing", "Undone"}
    /\ undoExecutions \in 0..2
    /\ userUndoPhase \in {"Idle", "Claimed", "Done"}
    /\ verifyDone \in BOOLEAN
    /\ cmdInPending \in BOOLEAN /\ cmdInHeld \in BOOLEAN
    /\ callerToldFailed \in BOOLEAN /\ cmdExecutedOnAgent \in BOOLEAN

Init ==
    /\ undoState = "Ready" /\ undoExecutions = 0
    /\ userUndoPhase = "Idle" /\ verifyDone = FALSE
    /\ cmdInPending = TRUE /\ cmdInHeld = TRUE
    /\ callerToldFailed = FALSE /\ cmdExecutedOnAgent = FALSE

UserClaimUndo ==
    /\ userUndoPhase = "Idle" /\ undoState = "Ready"
    /\ undoState' = "Undoing" /\ userUndoPhase' = "Claimed"
    /\ UNCHANGED <<undoExecutions, verifyDone, cmdInPending, cmdInHeld, callerToldFailed, cmdExecutedOnAgent>>

UserFinishUndo ==
    /\ userUndoPhase = "Claimed"
    /\ undoState' = "Undone" /\ userUndoPhase' = "Done"
    /\ undoExecutions' = undoExecutions + 1
    /\ UNCHANGED <<verifyDone, cmdInPending, cmdInHeld, callerToldFailed, cmdExecutedOnAgent>>

VerifyClaimAndUndo ==
    /\ ~verifyDone /\ undoState = "Ready"
    /\ verifyDone' = TRUE /\ undoState' = "Undone"
    /\ undoExecutions' = undoExecutions + 1
    /\ UNCHANGED <<userUndoPhase, cmdInPending, cmdInHeld, callerToldFailed, cmdExecutedOnAgent>>

\* Transient disconnect (gone = FALSE): settles non-held commands only, preserves held command
ChatTransientDisconnect ==
    /\ cmdInPending /\ cmdInHeld
    /\ UNCHANGED vars

\* Terminal disconnect (gone = TRUE): clears held AND settles pending
ChatGone ==
    /\ cmdInPending /\ cmdInHeld
    /\ cmdInPending' = FALSE /\ cmdInHeld' = FALSE /\ callerToldFailed' = TRUE
    /\ UNCHANGED <<undoState, undoExecutions, userUndoPhase, verifyDone, cmdExecutedOnAgent>>

\* Reconnect succeeds: drains held and executes on agent
ChatReconnect ==
    /\ cmdInPending /\ cmdInHeld /\ ~callerToldFailed
    /\ cmdInHeld' = FALSE /\ cmdExecutedOnAgent' = TRUE
    /\ UNCHANGED <<undoState, undoExecutions, userUndoPhase, verifyDone, cmdInPending, callerToldFailed>>

Next ==
    \/ UserClaimUndo \/ UserFinishUndo \/ VerifyClaimAndUndo
    \/ ChatTransientDisconnect \/ ChatGone \/ ChatReconnect

Spec == Init /\ [][Next]_vars

NoDoubleUndo == undoExecutions <= 1
NoPhantomExecAfterError == ~(callerToldFailed /\ cmdExecutedOnAgent)
====
