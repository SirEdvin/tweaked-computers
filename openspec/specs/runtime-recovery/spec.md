# runtime-recovery Specification

## Purpose

Let a player open a supported save and repair individual computers before any player program can run.

## Requirements

### Requirement: Startup interlock
The synchronized startup setting `tc-recovery-mode` (Recovery Mode, default off) SHALL block all player Lua before the first possible dispatch and for the entire session when enabled. The setting SHALL NOT be a live control or an interruption mechanism. No load handler SHALL execute source or edit stored records.

#### Scenario: Recover a save with work ready immediately
- **WHEN** a player enables recovery before opening a supported save with a pending start, timer, click and Console command
- **THEN** none executes, including during configuration changes, subsequent ticks, joining or another save and reload in recovery
- **AND** the world continues to simulate and the local editor remains usable.

### Requirement: Preserve work without accumulating a second backlog
Suspension itself SHALL preserve drafts, saved and active revisions, generations, state, Console bindings, pending commands, admitted event order, absolute timer deadlines, subscriptions, loss counts and spent credits. The host SHALL suppress new guest notifications, dispatch, sampling for guest delivery and timer advancement during recovery. Normal physical removal, ownership revocation and explicit local interventions still apply.

#### Scenario: Isolate effects without destroying the run
- **WHEN** the first synchronized recovery update encounters transient program or Console outputs
- **THEN** it releases still-owned transient effects before ordinary delivery, without clearing a newer owner's bank, persistent monitor content, KV data or retained registrations
- **AND** it never restores an old output by replaying a write. Cleanup failures remain visible and block unsafe execution.

#### Scenario: The factory changes during repair
- **WHEN** signals change repeatedly, players click displays, timers become due and a wire disappears during recovery
- **THEN** no missed traffic or click history accumulates, maintenance still revokes stale authority, and KV expiry still follows simulation time
- **AND** removal of a physical computer cannot resurrect it on exit.

### Requirement: Selective restart and resumption
After saving, switching recovery off and reloading, the host SHALL recheck identities, live authority and device availability before dispatch. It SHALL resume unchanged eligible work without a new run, preserve FIFO and alternate work classes normally. It SHALL NOT replay completed effects or silently apply saved edits.

#### Scenario: Mixed factory on exit
- **WHEN** one computer was stopped, one had a new version applied, one was only saved and another was untouched
- **THEN** the stopped one stays stopped, the applied one receives exactly one pending start if declared, and the others keep their original active versions
- **AND** a previously pending startup runs at most once; a completed startup never runs again automatically.

#### Scenario: Elapsed simulation time and changed authorization
- **WHEN** several timer periods elapsed during recovery and a queued command lost its authorized session
- **THEN** each due one-shot has one delivery attempt, overdue intervals coalesce on the original schedule with a missed count, and normal overflow rules apply
- **AND** pending commands retain order but stale commands cancel visibly. Live subscriptions reconcile the current observation, not intermediate samples.
