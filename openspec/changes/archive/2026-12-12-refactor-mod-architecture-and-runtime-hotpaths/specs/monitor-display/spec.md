# Spec Delta

## MODIFIED Requirements

### Requirement: Bounded sparse animation presentation
The presenter SHALL retain bounded dirty-row metadata and MAY reuse unchanged native rows without preparing or retiring every grid row. Damage acknowledgement SHALL NOT consume later writes, coalesced pending changes or a newer full-invalidation epoch. Full clear, scroll, palette and geometry changes SHALL retain a conservative full-frame row path. Existing snapshot coherence, synchronous model visibility, admission, ownership, retirement and aggregate caps remain binding.

#### Scenario: Complete bounded chart frames at two-tick cadence
- **WHEN** the maintained smooth-sine-chart example updates all four selected screens every two actual simulation ticks within the documented scale-2 6×6 or mixed-layout test envelope and configured default guest budgets
- **THEN** headless acceptance measures at least 360 complete publication intervals per layout and engine mode, each at most two simulation ticks apart after warmup
- **AND** actual native fronts agree with one shared phase, including after ordinary cold reload and periodic rediscovery
- **AND** paused fixture snapshot-writing boundaries are separated from uninterrupted cadence windows; neither cadence nor scheduler profiles claim graphical-client FPS.

#### Scenario: A large old frame has accumulated later writes
- **WHEN** more model writes occur after a large snapshot is sealed and before it publishes
- **THEN** its prepaid acknowledgement consumes only matching rows from the same invalidation epoch and retains later changes for the next frame
- **AND** the presenter does not increase native-object, preparation-cell, commit or maintenance caps to conceal the cost.

### Requirement: Durable demand-driven progress
Save/load SHALL preserve accepted model state, valid complete fronts, selections, participation, pending work, paid progress and same-tick credits without guest replay or mutation on load. Unknown or legacy pre-0.1.24 retained formats SHALL remain recoverable and fail closed rather than being treated as empty work.

#### Scenario: Ordinary cold load at each work boundary
- **WHEN** a separate process loads an idle display, a partially participating selection, a pending snapshot, a partially prepared frame, a ready-but-deferred publication or unfinished retirement
- **THEN** the matching work state resumes deterministically with its exact accepted state and paid progress
- **AND** idle fronts are not unnecessarily rebuilt, staged objects remain hidden, completed guest effects do not replay and credits do not renew in the same tick.

#### Scenario: Upgrade an unchanged 0.1.16 wall
- **WHEN** a save created by pre-0.1.24 alpha (such as 0.1.16) lacks canonical demand bookkeeping or uses an unrecognized representation
- **THEN** the display remains inert with recoverable data preserved and fails closed without running a legacy inline upgrade or mutating state on load.

## REMOVED Requirements

### Requirement: Grouping-policy upgrade reconciliation
**Reason**: Pre-0.1.24 alpha grouping-limit upgrade reconciliation is retired along with legacy alpha upgrade paths.
**Migration**: Build or refresh walls under the canonical 0.1.24 6×6 grouping policy.

### Requirement: Row model upgrade
**Reason**: Legacy per-cell monitor model and per-cell front upgrade paths are retired so presentation hot paths operate exclusively on the canonical row-text representation.
**Migration**: Start from a canonical 0.1.24 save. Retained pre-row-model monitor data fails closed with a diagnostic rather than being silently reset.
