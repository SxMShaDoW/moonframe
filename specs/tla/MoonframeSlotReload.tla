---- MODULE MoonframeSlotReload ----
EXTENDS Naturals

\* Models moonframe-core::workspace::Slot after bundling (Module, source)
\* in active/rollback slots and borrowing `restored` until load succeeds.
VARIABLES moduleLayer, sourceLayer, rollbackModule, rollbackSource, restoredState

vars == <<moduleLayer, sourceLayer, rollbackModule, rollbackSource, restoredState>>

TypeOK ==
    /\ moduleLayer \in {"None", "Pkg", "App"}
    /\ sourceLayer \in {"None", "Pkg", "App"}
    /\ rollbackModule \in {"None", "Pkg", "App"}
    /\ rollbackSource \in {"None", "Pkg", "App"}
    /\ restoredState \in {"Saved", "ConsumedByRunning"}

Init ==
    /\ moduleLayer = "None"
    /\ sourceLayer = "None"
    /\ rollbackModule = "None"
    /\ rollbackSource = "None"
    /\ restoredState = "Saved"

\* Initial or overlay load of layer L succeeds (atomically updates module + source, consumes restored)
LoadOk(layer) ==
    /\ rollbackModule' = moduleLayer
    /\ rollbackSource' = sourceLayer
    /\ moduleLayer' = layer
    /\ sourceLayer' = layer
    /\ restoredState' = "ConsumedByRunning"

\* Failed load preserves running (module, source) and keeps `restored` intact when unloaded
LoadFail(layer) ==
    /\ IF moduleLayer = "None" THEN
           /\ sourceLayer' = layer
       ELSE
           /\ UNCHANGED sourceLayer
    /\ UNCHANGED <<moduleLayer, rollbackModule, rollbackSource, restoredState>>

\* View succeeds: clears rollback
ViewOk ==
    /\ moduleLayer /= "None"
    /\ rollbackModule' = "None"
    /\ rollbackSource' = "None"
    /\ UNCHANGED <<moduleLayer, sourceLayer, restoredState>>

\* View fails: atomically rolls back BOTH module and source
ViewFail ==
    /\ rollbackModule /= "None"
    /\ moduleLayer' = rollbackModule
    /\ sourceLayer' = rollbackSource
    /\ rollbackModule' = "None"
    /\ rollbackSource' = "None"
    /\ UNCHANGED restoredState

Next ==
    \/ \E l \in {"Pkg", "App"} : LoadOk(l)
    \/ \E l \in {"Pkg", "App"} : LoadFail(l)
    \/ ViewOk
    \/ ViewFail

Spec == Init /\ [][Next]_vars

\* Safety invariant 1: Reported source layer (used by devtools_trusted) always matches running VM
TrustMatchesRunningCode ==
    (moduleLayer /= "None") => (sourceLayer = moduleLayer)

\* Safety invariant 2: Saved persisted state is never lost while no module has loaded
NoPersistedStateLoss ==
    (moduleLayer = "None") => (restoredState = "Saved")
====
