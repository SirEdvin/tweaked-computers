# Spec Delta

## ADDED Requirements

### Requirement: Local recovery controls
The existing editor SHALL identify Recovery Mode, explain how to resume, and allow authorized local repair without executing guest code. The editor SHALL retain its revision, target, reach and conflict checks. Recovery SHALL NOT add remote administration. The editor SHALL distinguish a suspended run, a stopped run and a replacement awaiting activation.

#### Scenario: Repair one computer
- **WHEN** a player opens a suspended computer and saves an edit
- **THEN** the old active revision remains suspended and the new revision is stored separately
- **AND** validation and Reference remain available, but Console execution is disabled.

#### Scenario: Apply without starting
- **WHEN** the player uses Run/Apply on a valid saved revision in recovery
- **THEN** only that computer replaces its old run, cancels the retired generation's work and retains explicit state
- **AND** the replacement cannot run until a normal reload. A failed or conflicting apply leaves the original intact.

#### Scenario: Remove a suspect workload
- **WHEN** the player uses Stop in recovery
- **THEN** the selected run and its pending startup, timers, subscriptions and deliveries retire without deleting saved source or explicit state
- **AND** Stop and successful Run/Apply also reset that computer's Console session and cancel its pending commands. Confirmed Reset Shell can do this without retiring the program.

### Requirement: Inspect event loss
Maintenance SHALL show retained totals by event and capacity reason independently of Console history, including in recovery. Help SHALL explain that a stalled program requires a reload with Recovery Mode enabled and that unsaved work can be lost.

#### Scenario: Warning scrolls away
- **WHEN** a player opens Maintenance after a dropped delivery and subsequent Console truncation
- **THEN** the affected computer still shows the loss and whether entries or bytes ran out.

## MODIFIED Requirements

### Requirement: Source-located diagnostics and bounded output
Validation and runtime failures SHALL identify the active/saved revision, handler and original source location where available. Output SHALL be bounded by aggregate bytes including entry metadata, with visible truncation. Errors MUST NOT expose host objects, private internals or generated-code-only locations to the player.

#### Scenario: Error after successful actions
- **WHEN** a program faults after previous successful peripheral operations
- **THEN** the console reports the fault and stopped/faulted state without claiming those earlier operations were rolled back.
