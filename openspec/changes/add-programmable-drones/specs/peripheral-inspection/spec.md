# Spec Delta

## MODIFIED Requirements

### Requirement: Non-mutating inspection and explicit availability
Inspectors SHALL NOT execute guest code, edit data/configuration, create subscriptions, claim output ownership or alter display contents. Custom-device identity, KV contents, target inventories and live logic input queries SHALL require no electricity. Current identity, scope and access checks SHALL remain mandatory; unavailable details SHALL be labelled rather than represented as an empty successful result.

#### Scenario: Unpowered peripheral
- **WHEN** an authorized player opens a power-free custom peripheral without electrical coverage
- **THEN** the name remains copyable and its normally supported details are available without an unpowered label
- **AND** actual validation failures remain explicit, retained data is not erased and stale snapshots are not presented as current.

#### Scenario: Browse without effects
- **WHEN** a player opens, selects, refreshes and closes an inspector
- **THEN** database values/deadlines, factory settings, output ownership, program state and monitor model revisions remain unchanged by inspection.

#### Scenario: Inspect a station during a power failure
- **WHEN** an authorized player opens a Drone Station without sufficient energy
- **THEN** the station shows its copyable peripheral name, registered count, capacity, affected drone IDs and the power wait without claiming a fault.
- **AND** opening it does not submit work, change cargo or block normal player access to storage.

## ADDED Requirements

### Requirement: Drone building interaction
A Drone Station SHALL offer local read-only fleet inspection alongside explicit bay and storage interactions. A Drone Dock SHALL offer ordinary storage access without a controller or a peripheral identity. Neither building SHALL expose implementation helpers as separate controls.

#### Scenario: Open with no computer
- **WHEN** a player opens either building without any wired computer
- **THEN** both show actual warehouse contents, fluid type, amount and capacity. Only the station shows drone membership and permits registration and retrieval.
