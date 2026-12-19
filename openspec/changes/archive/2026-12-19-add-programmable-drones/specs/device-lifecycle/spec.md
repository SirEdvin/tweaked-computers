# Spec Delta

## MODIFIED Requirements

### Requirement: Base-game progression and queryable limits
Mod-built devices SHALL use base materials and circuit-network progression; ordinary radar modems SHALL retain vanilla radar progression without a new unlock. The optional advanced radar SHALL use its six-pack research. Recipe figures and unchanged native-radar power figures SHALL be documented before release; only Drone Stations among custom devices SHALL require power for work. Resource and geometry limits SHALL be queryable and frozen only after the supported acceptance envelope is measured.

#### Scenario: Unsupported capacity is requested
- **WHEN** a player program exceeds a published device limit
- **THEN** it receives a documented refusal without corrupting accepted state or causing an unbounded simulation workload.

#### Scenario: Ordinary radar already craftable
- **WHEN** a force can already craft vanilla radar and has access to computers
- **THEN** it can use a locally wired radar as a modem without researching an additional ordinary-modem technology.

#### Scenario: Unlock drone hardware
- **WHEN** a base or Space Age force meets the drone technology prerequisites on a new or upgraded save
- **THEN** it can research and craft stations, docks and drones without an expansion-only ingredient or a second unlock of completed research.

### Requirement: Power-free custom composite devices
Computer, KV Database, Monitor, Logic Handler, Configurator, Recipe Searcher, Factoriopedia Interface, Production Statistics and Dashboard Interface SHALL consume no electricity and require no electrical supply. No active power helper or recurring electrical-availability tracking SHALL remain for these families. Both radar tiers and the native programmable speaker retain existing native electricity behavior.

#### Scenario: Every custom family outside electrical coverage
- **WHEN** each listed power-free device is placed and used without any electrical network in base or Space Age
- **THEN** its ordinary services, Console, outputs, display, UI and controls work subject to non-power validation; no electric helper, drain or misleading low-power warning is created.

#### Scenario: Native exceptions
- **WHEN** an ordinary radar, advanced radar or programmable speaker is present
- **THEN** its existing energy source, consumption, scanning/audio/circuit behavior and native UI are unchanged; operation-time checks retain E_UNPOWERED where required.

#### Scenario: Power cycle with retained content
- **WHEN** the surrounding factory loses electricity while the listed devices retain source, data, output and display state
- **THEN** the listed devices do not pause, blank, clear outputs, discard events or require restoration work merely because supply changed.

#### Scenario: Station without supply
- **WHEN** a station runs out of energy while its computer and a dock remain functional
- **THEN** only unpaid drone work waits. Item and fluid storage, the computer and the dock remain usable without electricity.
