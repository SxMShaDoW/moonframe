---- MODULE ProvidersWasmReload ----
EXTENDS Naturals

\* Models moonframe-providers Running::live() peeling & stopping superseded unready build B
\* when reload C arrives, keeping healthy A as C's fallback.
VARIABLES aPhase, bPhase, cPhase, aStop, bStop

vars == <<aPhase, bPhase, cPhase, aStop, bStop>>

TypeOK ==
    /\ aPhase \in {"Running", "Stopped"}
    /\ bPhase \in {"Building", "Cancelled", "Running"}
    /\ cPhase \in {"Absent", "Building", "Running"}
    /\ aStop \in BOOLEAN /\ bStop \in BOOLEAN

Init ==
    /\ aPhase = "Running" /\ aStop = FALSE
    /\ bPhase = "Building" /\ bStop = FALSE
    /\ cPhase = "Absent"

\* Reload C arrives while B is still building: Running::live() sets bStop = TRUE,
\* keeps healthy A underneath C.
ReloadC ==
    /\ cPhase = "Absent" /\ bPhase = "Building"
    /\ bStop' = TRUE
    /\ cPhase' = "Building"
    /\ UNCHANGED <<aPhase, bPhase, aStop>>

\* B finishes build and checks context.stopped() before activating
BChecksStop ==
    /\ bPhase = "Building"
    /\ IF bStop THEN
           /\ bPhase' = "Cancelled"
           /\ UNCHANGED <<aPhase, cPhase, aStop, bStop>>
       ELSE
           /\ bPhase' = "Running"
           /\ aStop' = TRUE /\ aPhase' = "Stopped"
           /\ UNCHANGED <<cPhase, bStop>>

\* C finishes build and activates over A
CActivates ==
    /\ cPhase = "Building"
    /\ cPhase' = "Running"
    /\ aStop' = TRUE /\ aPhase' = "Stopped"
    /\ UNCHANGED <<bPhase, bStop>>

Next == ReloadC \/ BChecksStop \/ CActivates
Spec == Init /\ [][Next]_vars

\* Once reload C has started, superseded build B must never activate
NoSupersededActivation == ~(cPhase \in {"Building", "Running"} /\ bPhase = "Running")
====
