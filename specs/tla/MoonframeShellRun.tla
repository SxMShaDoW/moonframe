---- MODULE MoonframeShellRun ----
EXTENDS Naturals

\* Models moonframe-shell::run::Run coordinated with (reaped, pipeClosed) condvar.
VARIABLES status, stopping, reaped, pipeClosed, pgidOwner, waitPhase, stopTimer

vars == <<status, stopping, reaped, pipeClosed, pgidOwner, waitPhase, stopTimer>>

TypeOK ==
    /\ status \in {"Running", "Exited0", "Stopped"}
    /\ stopping \in BOOLEAN
    /\ reaped \in BOOLEAN
    /\ pipeClosed \in BOOLEAN
    /\ pgidOwner \in {"OurGroup", "Free", "UnrelatedProc"}
    /\ waitPhase \in {"Waiting", "Draining", "Done"}
    /\ stopTimer \in {"None", "Armed2s", "Cancelled", "Fired"}

Init ==
    /\ status = "Running" /\ stopping = FALSE /\ reaped = FALSE /\ pipeClosed = FALSE
    /\ pgidOwner = "OurGroup" /\ waitPhase = "Waiting" /\ stopTimer = "None"

\* child.wait() returns: immediately sets reaped=TRUE and snapshots was_stopping
WaitReapsLeader ==
    /\ waitPhase = "Waiting"
    /\ reaped' = TRUE
    /\ waitPhase' = "Draining"
    /\ pgidOwner' = IF pipeClosed THEN "Free" ELSE "OurGroup"
    /\ UNCHANGED <<status, stopping, pipeClosed, stopTimer>>

\* Output pipe reaches EOF (all group members holding stdout/stderr exited)
PipeCloses ==
    /\ ~pipeClosed
    /\ pipeClosed' = TRUE
    /\ pgidOwner' = IF reaped THEN "Free" ELSE "OurGroup"
    /\ UNCHANGED <<status, stopping, reaped, waitPhase, stopTimer>>

\* OS can only recycle PGID once leader is reaped AND no group member holds the pipe
OsRecyclesPgid ==
    /\ pgidOwner = "Free"
    /\ pgidOwner' = "UnrelatedProc"
    /\ UNCHANGED <<status, stopping, reaped, pipeClosed, waitPhase, stopTimer>>

\* wait() finishes draining and commits final status using snapshot of `stopping`
WaitCommitsStatus ==
    /\ waitPhase = "Draining"
    /\ waitPhase' = "Done"
    /\ status' = IF stopping THEN "Stopped" ELSE "Exited0"
    /\ UNCHANGED <<stopping, reaped, pipeClosed, pgidOwner, stopTimer>>

\* Run::stop() checks status==Running && !stopping && !reaped
StopCalled ==
    /\ status = "Running" /\ ~stopping /\ ~reaped
    /\ stopping' = TRUE /\ stopTimer' = "Armed2s"
    /\ UNCHANGED <<status, reaped, pipeClosed, pgidOwner, waitPhase>>

\* Condvar wakes shell-stop when both reaped and pipeClosed are true
StopTimerCancels ==
    /\ stopTimer = "Armed2s" /\ reaped /\ pipeClosed
    /\ stopTimer' = "Cancelled"
    /\ UNCHANGED <<status, stopping, reaped, pipeClosed, pgidOwner, waitPhase>>

\* 2s timeout expires while either leader unreaped or grandchild still holds pipe
StopTimerFires ==
    /\ stopTimer = "Armed2s" /\ ~(reaped /\ pipeClosed)
    /\ stopTimer' = "Fired"
    /\ UNCHANGED <<status, stopping, reaped, pipeClosed, pgidOwner, waitPhase>>

Next ==
    \/ WaitReapsLeader \/ PipeCloses \/ OsRecyclesPgid
    \/ WaitCommitsStatus \/ StopCalled \/ StopTimerCancels \/ StopTimerFires

Spec == Init /\ [][Next]_vars

\* Never SIGKILL an unrelated process group after PGID was freed and recycled
NoPidReuseKill == ~(stopTimer = "Fired" /\ pgidOwner = "UnrelatedProc")

\* A leader reaped before stop() was called can never be marked Stopped
NoStatusClobber == ~(reaped /\ ~stopping /\ status = "Stopped")
====
