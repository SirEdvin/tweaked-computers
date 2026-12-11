# Spec Delta

## MODIFIED Requirements

### Requirement: Simulation timers and bounded queues
Timers SHALL use simulation ticks, persist deadlines and address named handlers. One-shot timers SHALL fire at most once; recurring timers SHALL not replay unbounded missed intervals. Event backlog SHALL remain bounded with visible fault-on-overflow behavior. Native circuit snapshot size SHALL not consume generic guest-payload byte/node capacity; circuit notifications SHALL still consume queue entries and bounded envelope accounting.

#### Scenario: Paused game and closed save
- **WHEN** simulation ticks do not advance
- **THEN** timer deadlines do not advance through wall-clock time.

#### Scenario: Overdue timer after a power interruption
- **WHEN** a pre-0.1.24 save with a legacy electrically paused run is loaded or an ordinary recurring timer is overdue
- **THEN** pre-0.1.24 unmigrated runtime metadata fails closed with recoverable data preserved rather than running an inline legacy upgrade
- **AND** ordinary canonical recurring timers still admit at most one overdue event with missed-interval count aligned to the original interval.

#### Scenario: Large observation fits an otherwise available queue
- **WHEN** a trusted circuit notification has more native signal data than generic Data/peripheral payload ceilings allow, but a queue entry and its envelope fit
- **THEN** its complete observation is retained and delivered without a size-induced fault or truncated arrays.

#### Scenario: Slow consumer still reaches backlog protection
- **WHEN** pending notifications exhaust the existing queue entry or envelope allowance
- **THEN** the existing visible overflow fault and output cleanup occur
- **AND** no unlimited backlog, drop-newest policy or suspension mechanism is introduced.

#### Scenario: Cold delivery preserves the accepted observation
- **WHEN** a save contains accepted subscriptions and large undispatched circuit events
- **THEN** cold load retains their observation data, ordering and run identity without startup or output replay
- **AND** subsequent dispatch does not reintroduce a generic payload ceiling or use retained observations to answer fresh reads.

### Requirement: Durable work membership
Save/load SHALL preserve runnable order, deadlines, active observations, pending maintenance and spent credits without startup replay or authoritative mutation in load callbacks. Stale identity/generation entries MUST NOT authorize work.

#### Scenario: Cold load with mixed work
- **WHEN** a save contains idle devices, queued commands/events, canceled timers, active subscriptions and pending presentation
- **THEN** each valid item continues once in deterministic order, idle devices remain unscheduled, canceled work stays canceled and same-tick credits do not renew.

#### Scenario: Late joining peer
- **WHEN** a peer joins while queued work and shared deadlines exist
- **THEN** all peers derive identical work order and effects from synchronized retained state, not a process-local rebuilt queue.

#### Scenario: Unsupported scheduling representation
- **WHEN** retained scheduling data cannot be safely validated
- **THEN** affected execution stays inert with an actionable diagnostic and preserved source/data, without resetting ledgers or silently rebuilding from untrusted metadata.

## REMOVED Requirements

### Requirement: Compatible guarded-runtime upgrade
**Reason**: Pre-0.1.24 alpha guarded-runtime and legacy ledger-v1 upgrade shims are retired.
**Migration**: Use a canonical 0.1.24 or fresh save. Pre-0.1.24 retained runtime metadata and version-1 ledgers fail closed with recoverable source/data preserved.
