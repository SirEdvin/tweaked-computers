# Tasks

## 1. Prove engine feasibility before production integration

- [x] 1.1 Preserve the original `api/` library outside the checkout. Run `openspec validate add-programmable-drones --strict` and `python tools/player_docs.py --check --change add-programmable-drones` with pinned LuaLS. Verify all three paths and no removals.
- [x] 1.2 Build a disposable 2.1.23 flight scene in base and Space Age. Prove actual arrival over buildings and water, enemy damage, interruption, cancellation, stale-event rejection and cold continuation. Inspect native client motion, shadows and map revelation. Stop for review on failure.
- [x] 1.3 Instrument matched empty, idle, flight, exploration and simultaneous-arrival scenes at 100 and 1,000 drones. Record total updates, Lua costs, generated chunks, arrival counts and backlog separately. Review the carrier choice against `design.md` before integrating it.
- [x] 1.4 Prove native warehouse, pipe, passive network contact and station buffer coexistence with a packaged scene. Verify rotation, selection, inserter access, connected tank conservation and removal. Stop if a helper leaks or a transfer changes unrelated contents.
- [x] 1.5 Compare real iron and uranium extraction to a powered electric drill. Prove target lifetime identity, product space checks, native fluid consumption, productivity and last-unit depletion. Preserve the setup and measured results, including failed attempts.

## 2. Introduce physical hardware and supported saves

- [x] 2.1 Add `tc-drones-per-station` in `settings.lua` with locale and startup default 10. Add base-compatible technology, recipes and item prototypes. Test new and already researched forces, a nondefault capacity and both content modes.
- [x] 2.2 Integrate the proven station and passive dock with `scripts/device-definitions.lua`, lifecycle handling and `control.lua`. Test partial placement rollback, rotation, cloning, helper ownership, storage preservation, surface deletion and safe removal in the engine.
- [x] 2.3 Add distinct original assets, connector geometry, status art and reproducible sources. Update closed asset and device inventories. Inspect all directions, icons, wiring and station energy feedback in both clients. Recheck old power-free devices.
- [x] 2.4 Initialize versioned fleet state through `scripts/registry.lua` on creation and supported configuration changes. Load a populated previous save. Assert unchanged existing identities and output, no `on_load` writes and safe rejection of unknown versions.
- [x] 2.5 Add dedicated registration bays and explicit retrieval, adoption and warehouse interactions. Test distinct IDs, item quality, lower capacity with occupied bays, destroyed-station recovery and wrong-force refusal. Document the controls and inspect live storage access without a computer.

## 3. Connect the station and execute orders

- [x] 3.1 Register `drone_station` in `scripts/services/peripheral.lua` and load its service during control parsing. Keep physical availability distinct from work energy. Test discovery, find, wrap, call, retained Console handles, color isolation, powerless calls and stale replacement refusal.
- [x] 3.2 Implement validated single and sequence submission, ticket ownership, cancellation and result acknowledgement. Test malformed tails, mutated arguments, simultaneous writers, failed prefixes, old acknowledgements and admission failure before effects.
- [x] 3.3 Integrate due work and station energy accounting with `scripts/scheduler.lua`. Assert zero idle worker visits, fair progress after budget deferral, no double debit, no paid work loss and normal neighboring service under low supply.
- [x] 3.4 Add `drone_complete` to `scripts/runtime/computer.lua` and registration cleanup. Test dual wires, grouped outcomes, listener retirement, full inbox loss counts, independent result reads, stopped controllers and Console registration refusal.
- [x] 3.5 Add station inspection alongside storage access. Verify copyable identity, bay usage, waits and honest stale status under admission pressure. Confirm close retires observation. Document ticket ownership, acknowledgement and power waits in player help.

## 4. Deliver physical flight and local observation

- [x] 4.1 Integrate the approved carrier, deployment, paid movement and recall. Verify a route longer than the full buffer can fund, mid-leg power loss, finite map edges, target arrival and cancellation in real ticks.
- [x] 4.2 Integrate progressive frontier generation and local charting. Assert shared requests on overlapping routes, bounded pending work, no forced map generation, no distant reveal on submission and cleanup after cancellation or surface loss.
- [x] 4.3 Expose fleet state, position, filters, scan, tile and target inspection. Test stale IDs at identical coordinates, range, hidden helpers, wrong force, unsupported targets and complete-result refusal. Document local access and exploration costs.
- [x] 4.4 Reconcile enemy kills, forced station loss and recovery suspension. Test spill counts, stranded cargo, same-surface adoption, invalidated commands and delayed native events across a cold save. Check the player-visible loss and recovery flow.

## 5. Deliver logistics, mining and construction

- [x] 5.1 Implement owned 16-slot base cargo and single-fluid storage. Apply research and quality upgrades. Test independent tanks, actual capacity growth and safe downgrade with occupied trailing slots. Document measured tuning and confirm the base game needs no quality mod.
- [x] 5.2 Implement exact item transfers using the real target store. Test stations, docks, normal and logistic chests, machine inputs, outputs, fuel and modules. Assert quality, tags, spoilage, filtered slots, partial refusal and inventory totals after reload.
- [x] 5.3 Implement indexed fluid transfers with temperature and filter checks. Exercise ordinary tanks, connected pipes, station and dock tanks, a processing unit assembler, chemical plant and refinery. Verify competing transfers, wrong ports and rollback without loss or duplication.
- [x] 5.4 Implement sustained mining and its three termination conditions. Test 0.25 speed and 90 kW, four-second iron cycles, depletion races, full holds, acid use, mid-cycle outages and fractional productivity across separate tickets and reload. Document energy and bonus accounting.
- [x] 5.5 Add direct placement and removal. Verify item debit, legal orientation, quality, real build observers, safe tree and rock yields, loaded buildings, collision refusal, protected entities and no ghost fulfillment. Document supported operations and refusal reasons.
- [x] 5.6 Add machine recipe and module management. Test locked and unavailable recipes, quality, active progress, surplus items, fluid displacement and incompatible modules. Demonstrate supply, production and collection without a dock. Confirm circuit controls remain unchanged.
- [x] 5.7 Add the `drop` command. Check item conservation, blocked positions, reach, stack data and cold reload. Record one drone mining iron ore and writing SUS on the ground.

## 6. Publish the approved API and verify the complete system

- [x] 6.1 Reconcile the approved drafts into canonical `api/`. Update `tools/lua_api.py`, `tools/api_reference.py`, `tools/player_docs.py`, topic navigation and closed family checks. Regenerate both references. Recheck the overlay with `--baseline-api` pointing to the preserved library. Verify exact method sets, event fields, nil handling and return arity against live calls.
- [x] 6.2 Add runnable examples for a mining and delivery loop and a construction and configuration sequence. Execute both on powered, wired stations. Verify dropped-notice recovery, real deposited output and successful lookup in the website and native Reference.
- [x] 6.3 Integrate contract fixtures into the smoke allowlist and CI. Update `tools/build.py` and `tools/test_build.py` package inventories for the new capabilities at promotion. Run `python tools/test_build.py`. Check player and test ZIP payloads independently. Keep change drafts out of both.
- [x] 6.4 Run packaged base and Space Age smoke and production-context cold fixtures with unchanged budgets. Compare uninterrupted and reloaded trajectories during flight, generation, mining, placement and outstanding results. Exercise Recovery Mode and a connected late join. Confirm matching receipts, clean exits and no replay.
- [x] 6.5 Repeat the full matched benchmark with real player programs, idle and active fleets, mining, equal cargo delivery, frontier routes and completion bursts. Verify 100 normal and 1,000 stress workers, exact useful work, no starvation and eventual drain. Publish costs, caveats and archive hashes. Stop for review if the measured model fails.
- [x] 6.6 Verify final native client appearance and interactions in both modes. Keep selected captures and timing evidence outside git. Verify `openspec validate add-programmable-drones --strict`, documentation freshness, production packaging and a clean scoped diff before handoff.

## Workflow follow-up

- At archive, synchronize the behavioral deltas separately from the already promoted declarations. Register the archived contract history and rerun the canonical package inventory checks.
