# Spec Delta

## MODIFIED Requirements

### Requirement: Save and migration integrity
This release SHALL require a new save. Supported saves SHALL preserve complete live state, data, deadlines and ownership. Previous, unknown or corrupt storage SHALL block activation without conversion, deletion or replacement. The diagnostic SHALL explain how to reopen the backup with the matching mod version. Load SHALL be read-only.

#### Scenario: Cold save/load
- **WHEN** the packaged mod saves a running factory and another process reloads it
- **THEN** identities, data, current display, timers and active source remain consistent without duplicate startup effects.

#### Scenario: An older factory is opened
- **WHEN** a prior-format factory is opened with this release in normal or Recovery Mode
- **THEN** neither guest code nor a migration runs and unsupported records are not initialized as empty data
- **AND** the error distinguishes the new-save requirement from a recoverable program fault.

### Requirement: Entity-owned computer data
A placed computer's saved source, label and explicit application state SHALL belong to that physical computer's save-backed logical record. Ordinary save/load and supported configuration changes MUST NOT reset placed-computer data or retarget player drafts. Physical replacement SHALL allocate a new identity; only explicit blueprint or qualifying undo snapshots SHALL supply its contents.

#### Scenario: Update a populated world
- **WHEN** a supported world with placed computers, active programs, stored state and retained player drafts changes its configuration
- **THEN** those placed records, running-program behavior and drafts remain intact without blanket resets or startup replay
- **AND** future computer item transport follows the plain-item policy.

#### Scenario: Stale handle or draft after restoration
- **WHEN** a computer is removed and a replacement or undo-restored computer appears at the same coordinates
- **THEN** it has a distinct logical identity, and stale wrappers, editor sessions and drafts cannot silently address the new computer.
