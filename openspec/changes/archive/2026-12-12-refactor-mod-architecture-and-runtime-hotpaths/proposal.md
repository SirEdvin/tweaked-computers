# Proposal

## Why

An architectural review of the 0.1.24 alpha mod identified eight concentrated performance, coupling, packaging, and technical-debt bottlenecks: unfiltered global entity events in `control.lua`, a 1.18 MB generated `api-reference.lua` scanned and lowercased across every topic on every Reference keystroke, a 518-line `scripts/registry.lua` god-module with `O(N)` entity scans and a layer inversion into monitor presentation internals, four-way copy-pasted maintenance-heap drain loops, production `control.lua` and shipped release archives carrying 148 lines of test/upgrade wiring plus ~3.3 MB of tests/docs/specs, inline pre-0.1.24 alpha compatibility branches and inert legacy prototypes on hot paths, a nested double `xpcall`+`pcall` service boundary in `environment.lua`, and full-computer/wire-graph scans on every `modem.transmit()`.

Addressing these together in one consolidated architectural cleanup removes megabase and multiplayer hot-path waste, cuts shipped release archive bloat, eliminates fragile duplicated rollback code, and simplifies the runtime to one canonical pre-beta schema before further feature growth.

## What Changes

- Filter native entity lifecycle events in `control.lua` with Factorio `LuaEventFilter` tables (keeping `script_raised_*` unfiltered where native filters are unsupported).
- Compact generated `scripts/ui/api-reference.lua` output in `tools/api_reference.py`, make `scripts/ui/help.lua`'s combined `text` lazy, and cache per-topic lowercase search strings lazily in RAM on first Reference open instead of allocating and lowercasing ~1 MB per keystroke.
- Split scheduling data structures (ready rotation list and binary min-heaps) out of `scripts/registry.lua`, invert `monitor_changed` to a registered hook, and track bound `unit_number` keys per device record so unbind/replace/remove run in `O(children)` rather than `O(all entities)`.
- Extract shared maintenance-clock draining (`scheduler.drain_clock`), reusable ordered-index helpers, and shared plain-table/dense-array validation helpers to remove four-way duplicated rollback loops and drifted validators.
- **BREAKING**: Split `tools/build.py` into a release default (excluding `tests/`, `docs/`, and `openspec/specs/` while retaining inert `api/*.d.lua` and `scripts/ui/api-reference.lua`) plus `--include-tests` for smoke/verification archives, and collapse the remaining test harness entry in `control.lua` into one compact table-driven dev hook.
- **BREAKING**: Drop pre-0.1.24 alpha save/blueprint compatibility shims, inert legacy prototypes (`tc-*` electric-energy-interface bodies and `tc-port-*` legacy ports), legacy schema-upgrade branches (`layout_version`, `availability_version`, `row_version`, `demand_version`, `work_version`, `tracking_version`, `ledger.version == 1`), and the eight obsolete upgrade drivers and upgrade test harnesses. Unsupported older saves continue to fail closed while preserving their stored data.
- Flatten the nested `xpcall` + `pcall` boundary in `scripts/runtime/environment.lua` into a single protected service boundary preserving exact error, poison, and `string` metatable semantics.
- Maintain a demand-updated index of `modem_message`-subscribed computers and open channels in `scripts/services/modem.lua` so `transmit()` skips unsubscribed computers and non-matching channels while keeping full red/green wire-authority verification on candidate computers.
- Align stale `2.0.77` local Factorio engine paths in `AGENTS.md` to the actual `gameitself/*-2.1.23` binaries.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `device-lifecycle`: Remove pre-0.1.24 alpha interaction/power-helper upgrade requirements, narrow blueprint/item continuity and monitor invalidation requirements to current canonical prototypes without legacy shell conversion, and align packaged-archive acceptance with release vs. `--include-tests` build modes.
- `monitor-display`: Remove pre-0.1.24 grouping-policy and per-cell row-model upgrade requirements, and remove untracked legacy per-cell front fallback from sparse presentation and durable demand-driven progress requirements.
- `radar-modem`: Remove pre-0.1.24 legacy computer-independent radar tracking upgrade requirement.
- `computer-runtime`: Remove pre-0.1.24 guarded-runtime upgrade requirement and legacy paused-upgrade/membership-migration scenarios while retaining fail-closed behavior on unsupported retained state.
- `lua-api-documentation`: Clarify that the default release package ships matching inert `api/*.d.lua` declarations and generated `scripts/ui/api-reference.lua` without bundling `tests/`, `docs/`, or `openspec/specs/`, while `--include-tests` test archives carry those verification inputs.

## Impact

- Runtime & prototypes: `control.lua`, `prototypes/devices.lua`, `scripts/registry.lua`, new focused scheduling-store/ordered-index/validator helper module(s) under `scripts/`, `scripts/scheduler.lua`, `scripts/lifecycle.lua`, `scripts/device-art.lua`, `scripts/network.lua`, `scripts/monitor-presentation.lua`, `scripts/rendering.lua`, `scripts/runtime/admission.lua`, `scripts/runtime/computer.lua`, `scripts/runtime/environment.lua`, `scripts/services/peripheral.lua`, `scripts/services/kv.lua`, `scripts/services/logic.lua`, `scripts/services/modem.lua`, `scripts/services/monitor.lua`, `scripts/ui/editor.lua`, `scripts/ui/help.lua`, `scripts/ui/interaction.lua`.
- Tooling & generated artifacts: `tools/build.py`, `tools/api_reference.py`, `tools/smoke.py`, `tools/monitor_animation.py`, `tools/monitor_demand.py`, `tools/monitor_performance.py`, `tools/scheduling_benchmark.py`, `tools/player_docs.py`, `scripts/ui/api-reference.lua`, `tools/test_build.py`, `tools/test_player_docs.py`, and removal of obsolete `tools/*_upgrade.py` / `tests/*_upgrade_engine.lua` harnesses.
- Developer docs: `AGENTS.md` (2.0.77 -> 2.1.23 local paths).
- Compatibility: **BREAKING** for saves or blueprints created before 0.1.24 that rely on legacy prototypes (`tc-*` electric-energy-interface, `tc-port-*`) or pre-0.1.24 unmigrated schemas. Existing public guest Lua programs, Console commands, and 0.1.24 canonical saves remain compatible without public API changes.

## API Impact

Status: none
Reason: No public guest namespace, function, method, alias, event, field, return arity, error code, or documented limit changes. All refactors are internal runtime, prototype-cleanup, tooling, and packaging improvements.
Compatibility: Existing guest Lua programs and Console commands remain source- and behavior-compatible; pre-0.1.24 alpha save/blueprint upgrade compatibility is intentionally dropped.
Reviewed-source: a2479c76e0cab8a50f1bbfbfdf7c54e93a2c7c89c2616c50abb3ae47ae03f9ae
