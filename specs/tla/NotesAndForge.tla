---- MODULE NotesAndForge ----
EXTENDS Naturals

\* Models fixed moonframe-notes base-checked recovery and moonframe-forge sign-in guard.
VARIABLES
    disk, journalBase, journalText, notePhase, externalEdited,
    forgeStatus, forgeWaiting, forgeCode, forgeFetching

vars == <<disk, journalBase, journalText, notePhase, externalEdited,
          forgeStatus, forgeWaiting, forgeCode, forgeFetching>>

TypeOK ==
    /\ disk \in {"V0", "V1", "V2"}
    /\ journalBase \in {"None", "V0"}
    /\ journalText \in {"None", "V1"}
    /\ notePhase \in {"Idle", "Crashed"}
    /\ externalEdited \in BOOLEAN
    /\ forgeStatus \in {"SignedIn", "Pending", "SignedOut"}
    /\ forgeWaiting \in BOOLEAN /\ forgeCode \in BOOLEAN /\ forgeFetching \in BOOLEAN

Init ==
    /\ disk = "V0" /\ journalBase = "None" /\ journalText = "None"
    /\ notePhase = "Idle" /\ externalEdited = FALSE
    /\ forgeStatus = "SignedIn" /\ forgeWaiting = FALSE /\ forgeCode = FALSE /\ forgeFetching = TRUE

NoteWriteAndCrash ==
    /\ notePhase = "Idle"
    /\ journalBase' = "V0" /\ journalText' = "V1" /\ disk' = "V1" /\ notePhase' = "Crashed"
    /\ UNCHANGED <<externalEdited, forgeStatus, forgeWaiting, forgeCode, forgeFetching>>

NoteExternalEdit ==
    /\ notePhase = "Crashed"
    /\ disk' = "V2" /\ externalEdited' = TRUE
    /\ UNCHANGED <<journalBase, journalText, notePhase, forgeStatus, forgeWaiting, forgeCode, forgeFetching>>

\* Recovery only writes when disk still matches journalBase or journalText
NoteRecover ==
    /\ notePhase = "Crashed" /\ journalText /= "None"
    /\ disk' = IF disk = journalBase \/ disk = journalText THEN journalText ELSE disk
    /\ journalBase' = "None" /\ journalText' = "None" /\ notePhase' = "Idle"
    /\ UNCHANGED <<externalEdited, forgeStatus, forgeWaiting, forgeCode, forgeFetching>>

ForgeStartSignIn ==
    /\ forgeStatus = "SignedIn" /\ ~forgeWaiting
    /\ forgeStatus' = "Pending" /\ forgeWaiting' = TRUE /\ forgeCode' = TRUE
    /\ UNCHANGED <<disk, journalBase, journalText, notePhase, externalEdited, forgeFetching>>

\* Unauthorized fetch does NOT overwrite active Pending sign-in
ForgeFetchUnauthorized ==
    /\ forgeFetching
    /\ forgeFetching' = FALSE
    /\ forgeStatus' = IF forgeStatus = "Pending" \/ forgeWaiting THEN forgeStatus ELSE "SignedOut"
    /\ UNCHANGED <<disk, journalBase, journalText, notePhase, externalEdited, forgeWaiting, forgeCode>>

Next ==
    \/ NoteWriteAndCrash \/ NoteExternalEdit \/ NoteRecover
    \/ ForgeStartSignIn \/ ForgeFetchUnauthorized

Spec == Init /\ [][Next]_vars

NoExternalEditClobber == externalEdited => (disk = "V2")
NoSignedOutWithPendingCode == (forgeStatus = "SignedOut") => (~forgeWaiting /\ ~forgeCode)
====
