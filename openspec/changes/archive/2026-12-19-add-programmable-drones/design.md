# Design

## Context

See `proposal.md` for motivation. `scripts/services/peripheral.lua:14` has a closed family list. Calls prove identity, generation, force, surface and wire reachability. `scripts/lifecycle.lua:83` checks physical availability. The same check currently supplies the `powered` field. Existing custom shells in `prototypes/devices.lua:30` use constant combinators with no electrical load.

`scripts/scheduler.lua:327` dispatches a ready computer at most once per tick. The scheduler already has demand checks and maintenance deadlines. A separate computer or guest callback for each moving drone would add work without improving flight.

## Goals / Non-Goals

**Goals:** Keep control at the station and cargo on the worker. Make paid progress, failure and cancellation observable after a cold load. Keep the cost of inactive fleets independent of their size in recurring Lua work.

**Non-Goals:** No new interpreter, general native object access, invisible logistics links, automatic route planner or new global budgets. No automatic extraction of oil or other fluid products. Fluid inputs for solid resources are in scope. Existing blueprint and undo rules still protect unrelated devices.

## Decisions

### 1. Measure flight before selecting a carrier

The Factorio 2.1.23 runtime API exposes `robot_order_queue` for reading, not assigning arbitrary destinations. Spider vehicle autopilot is not a flying robot controller. First test a commandable unit with a flight collision mask, no independent combat behavior and an airborne appearance. Test `radar_range` separately from terrain generation. Do not equate `on_ai_command_completed` with arrival. Check the current entity, ticket, leg, outcome and actual position. Stop old native work before issuing a replacement. A stale event alone must never advance a queue.

Use a disposable packaged scene before integrating the carrier. Prove flight over buildings and water, cancellation, enemy targeting, pause, recovery, synchronized arrival and cold continuation. Inspect actual client flight and map visibility in both modes. If native motion cannot satisfy these rules, stop for review with evidence. Do not substitute teleportation, an invulnerable sprite or a permanent per-tick movement loop.

Compare matched empty, idle and active scenes at 100 and 1,000 drones with production budgets. Include already generated and frontier routes. Use the same seeds, distances, power, cargo and completed trips. Compare with vanilla robots where workloads match. Measure whole updates separately from instrumented Lua phases, admission delays, queue drain, terrain requests and save growth. Report median and tail costs, exact samples and host contention. Reject idle fleet sweeps, unfinished work, persistent backlog after input stops, starvation and weakened checks. Review measured costs before integration; neither target implies a measured UPS rate.

### 2. Separate authority, storage and energy

Use one station Network socket and the ordinary wired peripheral service. Keep `lifecycle.available` a physical check for this family. Compute station energy status separately for metadata and UI. A lack of energy must not make the facade unreachable. Do not register docks, workers or storage helpers as network vertices.

Test a native container body for player and inserter access, a bound storage tank for pipes and a station-only electric buffer. A container does not provide a tank by itself. Retain the native storage window and attach a station panel for identity, bay actions, energy and order status. Keep storage access separate from read-only inspection. Verify actual pipe connections, wiring and selection before freezing footprints. Reuse device registration and lifecycle events, not assumptions that every body is a one-row combinator. Keep children private and identify them by owner and generation. Roll back partial builds. Do not duplicate storage through cloning, undo, mining, settings copy or blueprint tags.

Register drone items through explicit bay actions, not a scan of warehouse contents. Hold one representation per drone. Deployment creates a physical worker; recall flies it home and preserves cargo. Unload before item retrieval. Capacity reduction changes admission, not identities or existing ownership. Count a destroyed worker's unread ticket against its old bay until acknowledgement. Prevent manual removal that would lose contents. On forced station destruction, invalidate its tickets, recover docked items and spill recoverable stock once. Release deployed drones into a stranded state. Expose stranded IDs on local selection for explicit same-force, same-surface adoption in the station panel. Do not grant a global map search. Recheck proximity for work after adoption. An enemy kill of a worker is destructive, not item retrieval. Remove old indexes, report losses and never refund spent energy.

### 3. Use a single nonblocking executor

```text
wired submission --> accepted ticket --> current command --> next command
                             |                |                    |
                             |          wait for power             |
                             |          or terrain                 |
                             +--> cancel / fail / loss             |
                                        |                          |
                                        v                          v
                                  retained result <------ final success
                                        |
                                  acknowledge --> free drone or bay
```

Normalize a single command to a sequence. Use the existing arity, plain-data, depth, byte and work checks. Validate all command shapes before admission. Check changing world conditions at execution, not just at submission. For example, a full hold at submission can be empty after an earlier delivery. Preserve the copied order, station generation, current index, paid progress and result slot in synchronized storage. No functions or facades belong in orders.

One outstanding ticket per worker protects unread results without an unlimited history. Reserve result storage before issuing an effect. Advance the index at the commit boundary. Do not retry committed actions on cancellation, native callback reentry or load. Terminal results contain the final or interrupted index, not an array of historical snapshots. Use a separate placement order followed by inspection when later commands need the new target ID. Another controller may acknowledge a result first. Ticket comparisons prevent an old cancellation or acknowledgement from changing a later job.

Use the existing ready checks, maintenance work and ordered deadlines. Integrate with `control.lua` event registration rather than replacing handlers. Maintain only due work, native completions and power or terrain waiters. Use stable order and retain the next unserved worker under pressure. No guest calls from producers. Register `drone_complete` through the general handler path in `scripts/runtime/computer.lua`. Index interested runs at registration and retirement. Prove a current station path when admitting a notice, not through a continuous fleet topology scan. Group completions by station and tick. Use red before green for one delivery per registration. Follow the normal event loss policy. Results, not notifications, determine whether work ran.

### 4. Pay for progress, not the entire route

Consume station energy for short flight legs by distance. Select legs that fit the station buffer. Use the same path for recall. Normal flight has no station radius. If the native carrier needs help at the frontier, request missing chunks near the next leg asynchronously. Share waiters by surface and chunk. Wake only interested legs on generation and recheck availability. Never force generation, chart a distant target at submission or enumerate the entire route. Drop obsolete waiters. Reject invalid finite-map destinations. Verify that native pathfinding itself does not generate a distant corridor.

For mining, schedule paid portions of a cycle from simulation time. Accumulate only funded time at 90 kW per active drone. Fairly share a depleted buffer. A power outage preserves progress without free catch-up. Do not require an entire long cycle to fit one buffer. Check native drill timing and output against `data/base/prototypes/entity/mining-drill.lua` and `resources.lua` in the pinned engine. Base duration in seconds equals resource mining time divided by 0.25. Verify the actual missing-fluid and consumption behavior against a working drill rather than guessing fluid units from a prototype field.

Use the force mining drill productivity bonus at each committed base cycle. Retain fractional credit by drone and resource, not by queue. Include eligible bonuses in capacity checks. Share neither the credit nor extra depletion across miners. Prefer native product handling after proving exact conservation. Reject unsupported product rules before mutation instead of approximating yield. If several stop conditions coincide, honor a satisfied requested condition. Complete the last valid cycle only once. Report a failed condition when it prevents the requested goal.

### 5. Conserve cargo at the effect boundary

For `drop`, check reach and ground clearance at execution. Transfer one matching item to a native ground stack. Do not select another position on failure.

Use real stacks in an owned inventory. Preserve quality, spoilage, durability, tags and other stack state through native transfers. Never shrink over an occupied slot. Keep excess fluid available for withdrawal. Keep the drone tank separate with fluid name, quantity and temperature. Preserve the heat balance when combining the same fluid. No mixing different fluids.

Use capability-specific access to cargo, crafter input/output, fuel, modules and indexed fluid stores. Check actual native inventory type, machine recipe, port direction, filters, temperature and capacity again immediately before transfer. A tank connected to pipes needs a separate segment test. Do not assume its local storage equals the entire network. Avoid auto-selecting the first fluid box. Restrict command targets to the permitted physical entity, not arbitrary segments or hidden helpers. Test exact returned amounts from both sides. Preflight both ends and protect the source until the destination commits. Roll back a short transfer. If native rollback fails, isolate affected stores with a durable recovery record and explicit diagnostic. Never retry as if nothing happened.

Use opaque, generation-safe local target identities. For resources without a stable unit number, prove native lifetime identity in the prototype gate. Do not use bare coordinates as a substitute or permanently index every scanned entity. Recheck the exact target at each cycle. Scope scans to the actual reach and generated terrain, not map visibility alone. Enforce existing work admission and reject incomplete snapshots. Keep private inventories out of hostile observations.

For placement validate the actual placement item, range, quality, collision, direction and surface. Consume once and raise the proper lifecycle events. Prevent ghost revival, protected helper edits and unsafe self-removal. Preflight removal capacity before native mining, which can spill products. Validate explicit recipe selection, force unlocks, supported quality, locks and activity. Reject destructive transitions before calling the native setter. Account for all returned items and incompatible modules. Use the module inventory for installation and retrieval. Do not expose arbitrary circuit controls.

### 6. Progression and tuning

Use base computer and robot progression. Check already researched forces. Prefer existing worker robot research for cargo and flight improvements where it applies. Project bonuses explicitly onto custom workers; do not assume automatic inheritance. Apply quality to individual cargo and flight capability without changing station capacity. Preserve normal-tier operation without the quality mod. Keep mining productivity separate from speed. Proposed tuning inputs, not frozen requirements: 96 warehouse slots and 25,000 fluid units per building, 1,000 fluid units per worker. Publish measured values, upgrade formulas, reach, per-distance costs and non-mining costs before release. Do not change the confirmed 16 base slots, 10 default bays or mining baseline to pass a benchmark.

## Risks / Trade-offs

- [Generation and map growth] Incremental exploration still increases save size. Measure long flights and overlapping expeditions separately from travel on known terrain.
- [Fan-out and retention] A controller that never acknowledges results blocks only affected bays. Show outstanding tickets locally. Check maximum supported settings against complete fleet reads and single-ticket recovery before committing a setting domain.
- [Engine behavior] Flight, fluid segments and mining products require separate acceptance. Stop on a failed conservation or native feasibility gate rather than silently dropping a target class.
- [Power exception] Scope the four existing capability deltas to station behavior. Regression-test power-free devices and both native power consumers independently.

## Migration Plan

1. Preserve the original save, matching mod set and canonical API baseline. Extend supported saves with a versioned empty fleet section during initialization or configuration change. Never create it in `on_load`.
2. Restore only ephemeral bindings on load. Preserve deadlines, completion ordering, paid energy, cargo, identities and receipts. Check station, surface and force changes before continuing. Fail closed on unknown versions. During recovery suspend new work, reconcile previously paid native movement and handle physical losses without new guest events.
3. Promote the three reviewed `api/` drafts during implementation. No public identity is removed. Update closed family and event inventories, both reference generators, in-game help, examples and packaging checks. Recheck against the preserved API baseline. Synchronize behavioral deltas separately at archive time.
4. Verify a populated upgrade, separate cold reloads and connected late join. Roll back with the original save and matching archive. Do not load a fleet save under older code or delete the fleet data to downgrade.
