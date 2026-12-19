# drone-fleet Specification

## Purpose

Let a wired computer dispatch physical flying workers without a separate program or battery on each drone.

## Requirements

### Requirement: Fleet membership and capacity
A Drone Station SHALL register crafted drone items in dedicated bays, separate from warehouse cargo. Each registration SHALL bind one drone ID to one station. The synchronized positive integer startup setting `tc-drones-per-station` SHALL default to 10. Docked and deployed drones count equally. Research and quality SHALL NOT change that limit.

#### Scenario: Deploy and recover a drone
- **WHEN** a player registers a drone and a program deploys it, then recalls it
- **THEN** the same ID and quality follow the drone, without a usable duplicate item
- **AND** retrieval returns one matching item only after docking, unloading both stores and resolving pending work.

#### Scenario: Lower the setting with occupied bays
- **WHEN** an existing station has more drones than the new setting allows
- **THEN** it retains all drones, orders and cargo and can still command, recall and remove them
- **AND** new registration and adoption fail until space is available. Another station has its own capacity.

### Requirement: Shared sequential orders
The station SHALL accept one command or a dense nonempty ordered sequence through the same asynchronous service. Acceptance SHALL validate the whole request and copy it before returning a unique ticket. Each drone SHALL execute one sequence at a time. Other drones SHALL progress independently. No submitted value can execute Lua on the drone.

#### Scenario: Concurrent controllers
- **WHEN** two connected computers submit to one free drone on different colors
- **THEN** only the first admitted order owns the drone and the second gets a busy error without overwriting it
- **AND** modifying an argument after acceptance cannot change the order.

#### Scenario: Reject invalid tail
- **WHEN** a later command has unknown fields or the sequence exceeds the existing call envelope
- **THEN** submission fails with no ticket, partial queue, power cost or world effect.

#### Scenario: Failure or cancellation after a successful prefix
- **WHEN** an execution precondition fails or an authorized caller cancels the exact active ticket
- **THEN** stop the remaining sequence, retain completed work and report the terminal status, one-based command index and current operation progress
- **AND** cancellation of a stale ticket cannot affect another order.

### Requirement: Durable completion and batched delivery
The station SHALL retain each terminal result until explicit acknowledgement or station removal. An unresolved result SHALL prevent reuse of that drone or vacated bay. The `drone_complete` event SHALL notify each eligible general registration at most once per station and completion tick, independent of drone count or wire multiplicity. Results SHALL remain readable without a listener.

#### Scenario: Simultaneous arrivals with a full inbox
- **WHEN** several orders end at the same station on one tick and two subscribers have different inbox capacity
- **THEN** the available registration receives one station notification and the full inbox records one ordinary delivery loss
- **AND** either authorized reader can inspect all outcomes, including failures, without replay or automatic consumption.

#### Scenario: Transfer control
- **WHEN** the submitting computer stops, faults or disconnects after acceptance
- **THEN** station work continues, the disconnected caller loses access and another wired computer can read and acknowledge the exact results
- **AND** an old acknowledgement never clears a newer result. Console calls require no event subscription.

### Requirement: Station energy and interruption
Only the station SHALL draw electricity for drone work. Flight SHALL consume energy by distance in increments. Other physical commands SHALL consume energy for work performed. Idle drones SHALL have no energy cost or charging trips. A power shortage SHALL block unpaid progress, not discard work. The station SHALL resume fairly when energy returns.

#### Scenario: Flight costs more than a full buffer
- **WHEN** travel requires multiple buffer refills and supply fails during the flight
- **THEN** the drone finishes at most the paid portion, waits with its cargo and resumes without another charge for that portion.

#### Scenario: Power fails during a mining cycle
- **WHEN** a station cannot pay for more mining
- **THEN** paid progress survives and no unpaid output, depletion or fluid use occurs. Inspection and cancellation still work.

### Requirement: Physical flight and exploration
Drones SHALL fly at finite speed over water, terrain obstacles and buildings to valid positions anywhere on their station surface. They SHALL progressively generate terrain as needed and chart their vicinity for their force. Flight SHALL NOT depend on roboports, prior exploration or whole-route generation. A destination outside the surface MUST NOT grant access or cause endless retries.

#### Scenario: Long flight into unknown terrain
- **WHEN** several drones follow overlapping paths into ungenerated chunks
- **THEN** terrain becomes available near the advancing drones without synchronous generation or a request per drone for the entire path
- **AND** the distant destination is not revealed by submission. Drones wait safely for missing terrain and report arrival only at the destination.

#### Scenario: Interrupted travel
- **WHEN** a flight is interrupted, cancelled or superseded by physical removal
- **THEN** a late arrival signal cannot complete a different flight or trigger its next action.

### Requirement: Local perception and authority
Programs SHALL read current position and request local filtered scans, tile observations and entity details. Only a deployed drone in physical range can inspect or act on a target. Each effect SHALL check station ownership, target identity, force, surface, range and applicable permissions again. Coordinates SHALL NOT authorize mutation of a replacement.

#### Scenario: Survey and act
- **WHEN** a drone surveys a resource patch near a factory
- **THEN** the program can distinguish resource amounts, terrain and supported nearby targets without receiving native objects or unrelated private contents.

#### Scenario: Stale or distant target
- **WHEN** a target moves out of reach, changes force or is rebuilt at the same position before execution
- **THEN** the old command fails without affecting the replacement. Remote scans cannot reveal or generate distant terrain.

### Requirement: Loss and recovery of physical drones
Deployed drones SHALL be vulnerable to enemy attacks. Station loss SHALL invalidate orders and strand surviving deployed drones with their cargo. Explicit adoption SHALL require a free bay on the same force and surface. Ownership changes MUST NOT duplicate cargo, drone items or accepted operations.

#### Scenario: Destroy a loaded drone
- **WHEN** an enemy destroys a drone during travel or work
- **THEN** end the ticket as destroyed, spill recoverable item stacks at the loss site where possible and discard the ruptured tank contents
- **AND** no late work, refund or duplicate spill occurs. Report unrecoverable losses.

#### Scenario: Rebuild a station
- **WHEN** a station disappears and a new station occupies its position
- **THEN** the new station cannot use the old binding. A player can identify and explicitly recover a stranded drone at a compatible station.
- **AND** adoption retains the drone and cargo but does not restore old commands. Other forces cannot adopt it.

### Requirement: Deterministic persistence
Save and reload SHALL preserve ownership, cargo, identities, queues, paid progress, pending notifications and results. Recovery Mode SHALL preserve pending orders without starting new work or accumulating guest notifications. Destruction and necessary physical cleanup SHALL remain effective. Unsupported state SHALL fail closed without destructive repair.

#### Scenario: Cold reload and late join
- **WHEN** a game resumes with flight, terrain waits, partial extraction, a committed placement and unread results, or a peer joins
- **THEN** work order and cargo agree with uninterrupted execution. No startup, placement, payment or delivered event repeats.

#### Scenario: Recovery with pending work
- **WHEN** a supported save opens in Recovery Mode and subsequently resumes normally
- **THEN** no new drone operation starts during suspension. Reconcile physical changes before continuing valid work without catch-up effects.

### Requirement: Measured fleet scalability
The flight model SHALL pass a measured feasibility review before production integration. Both base and Space Age SHALL support a normal workload of 100 active drones and a stress workload of 1,000. These counts SHALL NOT impose a global cap. Idle drones SHALL require no recurring Lua movement, scan or command dispatch. Work pressure SHALL defer fairly without lost accepted effects.

#### Scenario: Compare matched simulations
- **WHEN** a controlled benchmark exercises empty, idle, flight, mining, transport, synchronized completion and unexplored routes at both populations
- **THEN** record total update time separately from Lua costs, queue latency, completed work and terrain generation. Verify workload counts and eventual drain under production budgets.
- **AND** a faster result from missing work, lost cargo, skipped safety checks or weaker budgets fails acceptance.