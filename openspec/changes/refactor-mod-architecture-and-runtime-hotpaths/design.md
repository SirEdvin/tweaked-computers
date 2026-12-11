# Design

## Context

See `proposal.md` for motivation and scope. All changes operate within Factorio 2.1.23's deterministic control stage (single `storage.tweaked_computers` root, empty `on_load`, no `require` inside events, no saved closures, fail-closed authority proofs). No public Lua API contract (`api/*.d.lua`) changes; `lua-api` is deliberately skipped under `API Impact: none`.

## Goals / Non-Goals

**Goals:**
- Eliminate unnecessary C++->Lua event crossings on non-TC entities in `control.lua`.
- Cut `scripts/ui/api-reference.lua` serialized size/parse overhead and remove per-keystroke full-corpus allocation in Reference search.
- Decompose `scripts/registry.lua` into focused modules, remove `O(N)` entity-binding scans, and eliminate layer inversions.
- Consolidate duplicated maintenance-clock drain loops, sorted-array cursor maintenance, and plain-table/dense-array validators.
- Separate release archives from test archives in `tools/build.py` and keep one compact table-driven dev hook in `control.lua`.
- Remove pre-0.1.24 alpha compatibility shims, inert legacy prototypes, and obsolete upgrade drivers so runtime hot paths assume one canonical schema.
- Flatten `environment.service` to a single protected call boundary and index `modem_message` subscribers and open channels in `modem.lua`.
- Align `AGENTS.md` local engine paths from 2.0.77 to 2.1.23.

**Non-Goals:**
- Changing any public Lua API signature, error code, work limit, or documented guest guarantee.
- Adding runtime `require()` inside events (forbidden by Factorio and `docs/runtime-foundation.md`).
- Introducing new external dependencies or altering device artwork/sprites.
- Full-client graphical/GPU FPS benchmarking (no rendering/visual changes).

## Decisions

### 1. Native `LuaEventFilter` registration in `control.lua`
Build a shared filter list from `scripts/device-definitions.lua` (canonical device entity names, pad names, plus `radar`, `tc-interplanetary-radar`, `programmable-speaker`, and `entity-ghost` for events that track ghosts or undo snapshots). Register `on_built_entity`, `on_robot_built_entity`, `on_space_platform_built_entity`, `on_player_mined_entity`, `on_robot_mined_entity`, `on_space_platform_mined_entity`, `on_entity_died`, `on_marked_for_deconstruction`, `on_cancelled_deconstruction`, and `on_entity_cloned` with their exact filters. Register `script_raised_built`, `script_raised_revive`, and `script_raised_destroy` separately without filters (Factorio does not support event filters on script-raised events).

*Alternative considered:* Filtering only custom device names and dropping ghosts from `on_built_entity`. Rejected because blueprint ghost tracking (`scripts/blueprints.lua`) and computer undo (`scripts/computer-undo.lua`) observe ghosts of TC devices; using `{filter='ghost_name', name=...}` narrows ghost events exclusively to TC device ghosts.

### 2. Compact `api-reference.lua`, lazy `help.text`, and cached Reference search
In `tools/api_reference.py`, serialize Lua table keys as bare identifiers where valid (`^[A-Za-z_][A-Za-z0-9_]*$`) and short double-quoted/escaped strings for single-line strings, reserving `[=[...]=]` only for strings containing newlines or awkward escapes. This dramatically reduces file size and parse cost while producing identical Lua table values.

In `scripts/ui/help.lua`, avoid building `M.text` eagerly at control load; expose a small helper (or metatable `__index` fallback for `M.text`) so any existing caller/test reading `help.text` gets the exact same concatenated string lazily without paying the RAM/CPU cost on every game load.

In `scripts/ui/editor.lua`, lazily populate a module-local (non-`storage`) `search_index[i] = string.lower(topic.title .. '\n' .. topic.text)` array on first Reference search/render, then reuse it across keystrokes with only `string.lower(query)` per keystroke.

### 3. Split `scripts/registry.lua` and add `O(children)` binding cleanup
Extract two small focused modules:
- `scripts/scheduling-store.lua`: owns the circular doubly-linked ready list (`ready_*`), binary min-heap (`deadline_*`, `next_timer`, `timer_*`, `maintenance_*`, `clock_due`), and the shared `ordered_insert` / `ordered_remove` helper for sorted ID arrays with cursor fixup.
- `scripts/runtime/validate.lua`: shared `plain_table`, `fields`, `dense_array`, and `arity` helpers reused across `logic.lua`, `monitor-presentation.lua`, `peripheral.lua`, `modem.lua`, `kv.lua`, and `configurator.lua`.

In `scripts/registry.lua`:
- Replace `monitor_changed`'s direct reach-in to `root.monitors.presentation` with a registered host callback (`registry.register_monitor_observer(fn)` registered by `scripts/monitor-presentation.lua`), matching `register_initializer` / `register_cleanup`.
- Maintain `rec.bound_units` (map of `unit_number -> true` stored in `rec`) updated in `bind` / `unbind_child` so `unbind_child`, `replace_physical`, and `remove` delete directly from `root.entities[unit]` in `O(children)` instead of scanning `pairs(root.entities)`.
- Keep existing `registry.*` forwarding methods where helpful so call sites stay minimal and clean.

### 4. Shared `scheduler.drain_clock` helper
Add `scheduler.drain_clock(kind, tick, spend, max_items, fn)` encapsulating `pcall(registry.maintenance_next, kind)`, clock initialization check, `log2` heap work charge, `scheduler.try_maintenance`, `retry` buffer, and rollback reinsertion on error. Replace the four duplicated loops in `scripts/lifecycle.lua`, `scripts/device-art.lua`, `scripts/scheduler.lua`, and `scripts/services/kv.lua`.

### 5. Drop pre-0.1.24 alpha compatibility, inert legacy prototypes, and upgrade drivers
- Delete inert legacy `electric-energy-interface` prototypes, `power` helpers, and legacy `tc-port-*` prototypes/items from `prototypes/devices.lua` (keeping only canonical `def.entity_name` bodies and `defs.pad_name(kind, role)` pads).
- Remove inline legacy upgrade/compat branches across `scripts/lifecycle.lua` (`layout_version`, `availability_version`, power helper retirement), `scripts/monitor-presentation.lua` and `scripts/rendering.lua` (`row_version`, `demand_version`, legacy per-cell front/staging cleanup), `scripts/registry.lua` (`work_version` / `tracking_version` migration paths), `scripts/runtime/admission.lua` (`ledger.version == 1` upgrade), `scripts/runtime/computer.lua` (guarded-runtime migration), and `scripts/network.lua`. Retain strict fail-closed validation so any old/corrupt save remains inert with recoverable data.
- Delete the eight obsolete upgrade drivers in `control.lua`, their `tests/*_upgrade_engine.lua` fixtures, and `tools/*_upgrade.py` + `tools/test_*_upgrade.py` scripts. Keep one compact table-driven dev-fixture hook in `control.lua` for `tc-runtime-smoke` (and `tc-monitor-demand-observer`).

### 6. Release-default vs. `--include-tests` packaging in `tools/build.py`
Default `tools/build.py` builds a clean player release ZIP containing `TOP` files, `api/README.md`, `api/*.d.lua`, and runtime directories (`scripts`, `prototypes`, `locale`, `vendor`, `assets`, `examples`) — excluding `tests/`, `docs/`, and `openspec/`. Passing `--include-tests` adds `tests/`, `docs/`, and `CONTRACT_FILES` (`openspec/specs/...`) for `tools/smoke.py`, `tools/monitor_animation.py`, `tools/monitor_demand.py`, `tools/monitor_performance.py`, `tools/scheduling_benchmark.py`, and `tools/player_docs.py`. Update `tools/test_build.py` to test both modes explicitly.

### 7. Single protected service boundary in `scripts/runtime/environment.lua`
Combine `scoped(host_index, host_failure, body, ...)` and the inner `pcall(fn, ...)` in `environment.service` into a single `xpcall` boundary: set `string_meta.__index = host_index`, push `service_frames`, invoke `xpcall` once with a handler that marks fatal control/error state, restore `string_meta.__index` and pop `service_frames` in one cleanup block, then run `E.check()` and output validation/snapshotting. Exact charge order, fatal-control escape, poison propagation, and `string` metatable isolation are preserved.

### 8. Indexed modem subscribers and open channels in `scripts/services/modem.lua`
Maintain two synchronized, save-backed indexes under `storage.tweaked_computers` (initialized alongside existing service indexes, never in `on_load`):
- `modem_subscribers`: set of computer IDs that currently hold at least one `modem_message` subscription (maintained on `computer.on`/`off`/cleanup/removal via hooks or `registry`).
- `modem_channels`: `channel -> { [radar_id] = true }` (maintained on `modem.open`, `close`, `closeAll`, scope reset, and radar removal).

On `modem.transmit(ch, reply, value)`, first check `modem_channels[ch]` for eligible receivers matching force/surface/tier (excluding sender). If none exist, skip walking any computer wire graphs (still charging the bounded base routing fee and rate-limit check). When eligible listening radars exist, iterate only `modem_subscribers` (sorted deterministically by ID) matching force/surface, and run full red+green `peripheral.inventory` wire-authority proofs on those candidate computers, preserving all existing wire-walk authority, candidate-limit, and delivery-limit semantics.

### 9. Align `AGENTS.md` local Factorio paths
Update the stale `2.0.77` paths in `AGENTS.md` to the actual local `gameitself/headless-2.1.23`, `gameitself/base-2.1.23`, and `gameitself/space-age-2.1.23` executables matching `docs/documentation-maintenance.md`.

## Risks / Trade-offs

- [Event filter omission breaks a lifecycle or undo edge case] -> Audit every entity name and ghost filter in `control.lua` against `scripts/lifecycle.lua`, `scripts/blueprints.lua`, `scripts/computer-undo.lua`, and `scripts/rendering.lua`, and verify with full headless smoke suites in base and Space Age.
- [Flattening `environment.service` changes fatal-control propagation or `string_meta` restoration on nested `pcall`] -> Verify with `tests.runtime_contract`, `tests.shell_contract`, and `tests.runtime_scaffold_engine` cold/hot runs.
- [Modem channel/subscriber index drifts out of sync on computer stop/removal or radar scope change] -> Update both indexes in exact lifecycle/cleanup hooks (`registry.register_cleanup`, `computer` subscribe/unsubscribe, `radar` channel clear/reset) and validate with `tests.modem_engine` + cold reload.
- [Dropping pre-0.1.24 legacy compatibility breaks existing alpha saves] -> Explicitly accepted by user; document as breaking in `proposal.md` and release notes, and preserve fail-closed behavior so unknown older state is never silently overwritten.
- [Removing `tests/`/`docs/`/`openspec/` from default release ZIP breaks tooling expecting them] -> Update all test/harness callers and `tools/test_build.py` to pass `--include-tests` when building verification archives and assert both release and test-archive inventories.

## Migration Plan

No automated migration from pre-0.1.24 saves. Canonical 0.1.24 saves continue working; `modem_subscribers` and `modem_channels` indexes are lazily/synchronously initialized via `registry.register_initializer` in `on_configuration_changed` / `on_init` without mutating state in `on_load`. Rollback is reverting the PR branch before release.
