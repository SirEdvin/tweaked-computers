# drone-work Specification

## Purpose

Let player programs use drones for mining, construction and direct factory supply without mandatory intermediate storage.

## Requirements

### Requirement: Mixed storage and passive docks
Each Drone Station and Drone Dock SHALL provide an item warehouse and an independent tank for one fluid at a time. Both SHALL accept ordinary inserter and pipe connections. Docks SHALL need no electricity, control no drones and supply no flight energy. Drones from any station of the same force on that surface SHALL be able to use them within reach.

#### Scenario: Supply a mining outpost
- **WHEN** a pipe fills a dock with sulfuric acid and a drone deposits ore there
- **THEN** an inserter can remove the ore and another station's drone can take acid. Neither drone needs to register at the dock.

#### Scenario: Remove occupied infrastructure
- **WHEN** a player tries to recover a building with cargo, registered drones or unread results
- **THEN** refuse unsafe removal with a specific reason or return all recoverable contents exactly once. Never leave accessible duplicates or orphan storage.

### Requirement: Drone cargo and progression
A normal drone SHALL start with 16 stack slots and a separate single-fluid tank. Research SHALL improve the fleet and quality SHALL improve the individual drone where available. Both SHALL increase carrying capacity. Programs SHALL be able to read effective capacities, speed and reach. Existing cargo SHALL survive a reduction in capacity.

#### Scenario: Unequal workers
- **WHEN** two drones of different qualities share a station and the force completes cargo research
- **THEN** both gain capacity and the higher quality drone retains its advantage. Base-only saves require no quality dependency.

#### Scenario: Capacity falls below occupied storage
- **WHEN** a research change leaves items in excess slots or excess fluid in the tank
- **THEN** withdrawals remain possible, new loads cannot exceed effective capacity and no stack or fluid disappears during resize or reload.

### Requirement: Direct physical transfers
Drones SHALL inspect and transfer items and fluids with compatible stations, docks, ordinary and logistic chests, storage tanks and machine ports. An exact transfer SHALL conserve count, identity, quality, stack data, fluid amount and thermal energy subject to native mixing rules. The target SHALL obey native filters, recipe restrictions and available capacity. No barrel or intermediate dock is required.

#### Scenario: Supply and collect directly
- **WHEN** a drone collects circuits from chests and sulfuric acid from a tank
- **THEN** it can supply the corresponding item and fluid inputs of a processing unit assembler and collect its finished products.

#### Scenario: Multiple ports
- **WHEN** a program selects a compatible fuel slot, furnace input, chemical plant output or one of several refinery fluid connections
- **THEN** only the selected logical store participates. Invalid directions, wrong fluid, locked slots and incompatible quality fail without transfer.

#### Scenario: Competing transfers
- **WHEN** another device removes stock or fills the destination before a queued exact transfer
- **THEN** refuse that operation without a partial debit or duplication. Keep earlier successful transfers committed.

### Requirement: Ground delivery
A deployed drone SHALL put one matching cargo item on clear, generated ground within reach. It SHALL preserve the item quality and stack data.

#### Scenario: Write with mined ore
- **WHEN** the drone drops one iron ore at each specified free position
- **THEN** each position contains one real item and the cargo decreases by one per drop.

#### Scenario: Refuse an unavailable drop
- **WHEN** the position is blocked or out of reach, the drone is docked or the item is absent
- **THEN** the command fails without changing cargo or putting an item at another position.

### Requirement: Sustained resource extraction
A drone SHALL mine a selected finite solid resource for a requested number of base cycles, until full or until depletion. Base speed SHALL be 0.25 against the resource mining time. Each actively mining drone SHALL draw 90 kW from its station. Mining SHALL require actual deposit stock, product space and any required fluid in the drone tank. Idle time SHALL NOT count as mining.

#### Scenario: Replace an electric mining drill
- **WHEN** a base drone and unmodified electric mining drill mine equivalent ordinary iron without bonuses or interruptions
- **THEN** the drone produces one ore in four simulation seconds, using 360 kJ. The drill produces one in two seconds at the same power.

#### Scenario: Refill for uranium
- **WHEN** a drone loads sulfuric acid from a station, dock or tank and mines uranium
- **THEN** each base cycle consumes the same required fluid as the equivalent native operation. A missing or wrong fluid prevents further depletion and production.

#### Scenario: Full hold or shared last resource
- **WHEN** a product would not fit or another miner removes the final resource
- **THEN** stop before the invalid cycle, report the reason and actual completed cycles. Only the matching requested stop condition counts as success.
- **AND** no spill, negative deposit, silent switch to another patch or extra fluid debit occurs.

### Requirement: Mining productivity
Mining SHALL apply the force's current mining drill productivity bonus to eligible products. Bonus yield SHALL require no extra resource, fluid, time or energy. Fractional progress SHALL survive separate orders, cancellation and save/load for the same drone and resource type. Non-resource removal SHALL receive no mining productivity bonus.

#### Scenario: Interrupted productive mining
- **WHEN** a drone completes ten iron cycles at a ten percent bonus with sufficient space, across a stop and reload
- **THEN** it obtains eleven iron ore and consumes ten resource units. A change to another resource cannot claim that iron credit.

### Requirement: Direct construction and removal
A drone SHALL place a real building from carried stock at a legal nearby position with the selected direction and quality. It SHALL clear mineable trees and rocks and remove eligible same-force buildings into its cargo. These actions SHALL respect collision, surface, ownership and mining rules and preserve recoverable contents. Blueprint processing and ghost fulfillment are excluded.

#### Scenario: Build and configure
- **WHEN** a drone places an assembler successfully
- **THEN** consume one matching item and make the new entity identifiable for later configuration. Normal build observers see one placement.

#### Scenario: Rejected construction or demolition
- **WHEN** placement is blocked, a target is hostile or protected, or a full chest and its contents cannot fit safely
- **THEN** leave the world and cargo unchanged for that operation. Do not spend a construction item or spill contents.

#### Scenario: Clear obstacles
- **WHEN** a drone removes a tree or mineable rock with enough room
- **THEN** remove the target once and deliver its actual products to drone cargo, not a synthetic fixed yield.

### Requirement: Local machine configuration
Drones SHALL read, select and clear compatible unlocked recipes with quality on machines that support explicit recipe selection. They SHALL inspect, install and retrieve compatible modules using physical cargo. Changes SHALL respect recipe locks and native restrictions. This authority SHALL NOT grant circuit configuration access.

#### Scenario: Change production
- **WHEN** an empty, idle assembler accepts a recipe and a compatible module from the drone
- **THEN** subsequent reads report the selected recipe, quality and installed module. Retrieval returns that actual module once.

#### Scenario: Prevent destructive reconfiguration
- **WHEN** a change could lose active progress, discard fluid or displace items without a safe destination
- **THEN** refuse before mutation. The player can empty the machine and retry without losing materials.