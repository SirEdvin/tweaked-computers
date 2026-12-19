# Proposal

## Why

Computers can control wired devices, but cannot move materials or build a remote outpost. A small fleet of high-capacity workers lets players program those jobs without running a Lua program on each robot.

## What Changes

- Add a wired Drone Station, a passive Drone Dock and craftable flying drones. Each building stores items and one fluid. Only the station controls drones and supplies their power.
- Set `tc-drones-per-station` to 10 by default. Give each drone 16 base slots and a separate tank. Improve individual drones through research and quality.
- Support single commands and ordered batches, cancellation, durable results and grouped completion notifications. Players write the job assignment logic.
- Fly over water and buildings across the same surface. Generate terrain progressively, reveal the local map and permit local scans. Enemies can destroy drones.
- Let a deployed drone put one cargo item on the ground at a specified position within reach.
- Transfer cargo directly to and from ordinary storage and machines. Place and remove buildings, select recipes and move modules. Mine continuously at base speed 0.25 and 90 kW per active miner with mining productivity research.
- Require engine and performance evidence before selecting a flight model. Test 100 active drones in normal play and 1,000 under stress. Neither count limits the global fleet.
- Exclude blueprint interpretation, ghost fulfillment, automatic job selection, onboard Lua, equipment grids and cross-surface flight.

## Capabilities

### New Capabilities
- `drone-fleet`: Station ownership, orders, results, power, flight, local perception, recovery and fleet performance.
- `drone-work`: Physical inventory, fluid transfers, sustained mining, direct construction and machine configuration.

### Modified Capabilities
- `device-lifecycle`: Make the Drone Station the exception to the custom-device electricity rule. Keep existing devices unchanged.
- `peripheral-network`: Include the station in wired discovery. Distinguish control access from energy for work.
- `peripheral-inspection`: Show station identity, capacity and power waits without blocking storage access.
- `device-visual-identity`: Show station energy status without adding power warnings to existing devices.

## Impact

Factorio 2.1 base and Space Age. No new dependency. Work affects settings, prototypes, assets, locale, control events, device registration, scheduling, services, inspection, saved data, examples, documentation and packaged tests. Extend supported saves without replacing devices. Keep unknown storage inert. No change to existing computer power, host budgets or Device Configurator authority.

## API Impact

Status: changed
Reason: Add the drone_station peripheral, typed commands and results, discovery metadata and a drone_complete event.
Compatibility: Additive. Existing methods retain their arity and semantics. Programs that enumerate every family must allow the new type. No existing subscription receives the new event without registration.

| Canonical path | Disposition | Removed identities |
| --- | --- | --- |
| api/drone-station.d.lua | added | - |
| api/events.d.lua | modified | - |
| api/peripheral.d.lua | modified | - |
