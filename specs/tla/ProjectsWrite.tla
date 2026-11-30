---- MODULE ProjectsWrite ----
EXTENDS Naturals, FiniteSets

CONSTANTS Writes
VARIABLES running, activeThreads

vars == <<running, activeThreads>>

TypeOK ==
    /\ running \in Writes \cup {"none"}
    /\ activeThreads \subseteq Writes

Init ==
    /\ running = "none"
    /\ activeThreads = {}

\* Rejections call record_action() and NEVER clear `running`.
StartWrite(w, authorized) ==
    IF ~authorized \/ running /= "none" THEN
        UNCHANGED <<running, activeThreads>>
    ELSE
        /\ running' = w
        /\ activeThreads' = activeThreads \cup {w}

CompleteWrite(w) ==
    /\ w \in activeThreads
    /\ activeThreads' = activeThreads \ {w}
    /\ running' = "none"

Next ==
    \/ \E w \in Writes, auth \in BOOLEAN : StartWrite(w, auth)
    \/ \E w \in Writes : CompleteWrite(w)

Spec == Init /\ [][Next]_vars

MutualExclusion == Cardinality(activeThreads) <= 1
RunningTracksActive == (running = "none") <=> (activeThreads = {})
====
