# Spec Delta

## MODIFIED Requirements

### Requirement: Integrated device wiring targets
A player SHALL connect a computer, database, monitor, Production Statistics device, dashboard, Drone Station, supported radar modem or vanilla speaker at a visible device socket. Normal selection/wiring MUST NOT expose an anonymous NETWORK tile or require an invisible separate tile. Hover identity and connector position SHALL identify the device; wiring SHALL use native red/green wires. Native radar/speaker attachment SHALL use existing connectors and preserve native opening behavior.

#### Scenario: Wire a computer directly to a monitor
- **WHEN** a player selects a red or green wire and connects the visible computer and monitor sockets
- **THEN** the wire attaches at those sockets, the targets are identified as computer and monitor, and discovery exposes the monitor on the chosen channel.

#### Scenario: Select without a wire
- **WHEN** a player selects or opens a mod-authored single-role device with no wiring tool
- **THEN** the device identity and supported device action are presented instead of an inert helper entity or vanilla combinator configuration dialog.

#### Scenario: Wire an existing vanilla radar
- **WHEN** a player connects a computer network socket to a vanilla radar's existing circuit connector
- **THEN** the radar becomes the local modem without an adapter item, separate helper socket or replacement of the radar entity.

#### Scenario: Open a registered speaker
- **WHEN** a player opens a vanilla speaker that is registered as a peripheral
- **THEN** its ordinary speaker configuration GUI opens without a replacement inspector, helper socket or change to native interaction.

#### Scenario: Wire a Production Statistics device
- **WHEN** a player wires a computer to the statistics device's visible Network socket
- **THEN** discovery exposes type `production_statistics` only through the selected same-color, same-force, same-surface physical path
- **AND** the device is a passive Network relay without exposing factory signals or bridging red and green.

#### Scenario: Discover a dashboard on both colors
- **WHEN** independent valid red and green paths reach a dashboard
- **THEN** both expose the same opaque physical identity with type `dashboard`, with separately authorized wrappers and shared content
- **AND** neither its UI nor its button subscriptions bridge those colors or make remote peripherals discoverable.

#### Scenario: Wire a station
- **WHEN** a computer connects to the visible station network socket over a valid same-color path
- **THEN** it discovers one `drone_station` facade and can use it through normal find, wrap and call operations.
- **AND** neither drone flights, shared storage, pipes nor docks extend peripheral discovery. A replacement needs a new binding.

### Requirement: Power-independent custom peripheral metadata and services
Custom endpoints SHALL accept calls without electricity and MUST NOT raise E_UNPOWERED for missing supply. Metadata SHALL retain its shape. Read powered live for native radar/speaker availability and Drone Station work energy. Other valid custom endpoints report true. Reachability, identity, scope and non-power diagnostics remain separate checks.

#### Scenario: Custom device with no electrical supply
- **WHEN** an authorized caller describes or invokes a power-free custom peripheral outside electrical coverage
- **THEN** metadata retains its existing fields and methods work without an electrical helper, subject to normal non-power validation.

#### Scenario: Native availability at use
- **WHEN** a radar or speaker loses supply between description and an active call
- **THEN** the call rechecks native availability and refuses with E_UNPOWERED before effects; prior metadata cannot authorize it.

#### Scenario: Native endpoint idle
- **WHEN** a remembered radar or speaker receives no operation, metadata request, transmission eligibility evaluation or explicit UI interaction
- **THEN** the mod performs no proactive power polling of that endpoint; native simulation continues independently.

#### Scenario: Station with an empty buffer
- **WHEN** a reachable Drone Station has no energy for work
- **THEN** powered is false without detach. Read, submit, acknowledge and cancel remain available with normal wire and scope checks.
- **AND** later payment still requires actual energy. A cached true value cannot fund an operation.
