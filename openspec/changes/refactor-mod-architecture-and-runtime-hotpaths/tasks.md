# Tasks

## 1. Packaging split, AGENTS.md alignment, and legacy alpha removal

- [x] 1.1 Update `AGENTS.md` local Factorio binary paths from `2.0.77` to `gameitself/headless-2.1.23`, `gameitself/base-2.1.23`, and `gameitself/space-age-2.1.23`, and verify the referenced headless binary reports `2.1.23`.
- [x] 1.2 Split `tools/build.py` into default release packaging (excluding `tests/`, `docs/`, and `openspec/`) and `--include-tests` test-archive packaging; update `tools/test_build.py` to verify both inventories and confirm `python3 -m unittest tools.test_build` passes.
- [x] 1.3 Delete inert legacy prototypes (`tc-*` electric-energy-interface bodies, power helpers, and `tc-port-*` legacy ports) from `prototypes/devices.lua`, remove pre-0.1.24 alpha compatibility/upgrade branches across `scripts/lifecycle.lua`, `scripts/monitor-presentation.lua`, `scripts/rendering.lua`, `scripts/registry.lua`, `scripts/runtime/admission.lua`, `scripts/runtime/computer.lua`, and `scripts/network.lua`, and remove obsolete `tools/*_upgrade.py`, `tools/test_*_upgrade.py`, and `tests/*_upgrade_engine.lua` harnesses; verify prototype loading and canonical save-load with `tools/smoke.py --fixture tests.lifecycle_engine --production-context --cold`.
- [x] 1.4 Replace the legacy upgrade-driver blocks and fixture boilerplate in `control.lua` with one compact table-driven dev-fixture hook and verify `tools/smoke.py` passes in base and Space Age.

## 2. Filtered native entity events in `control.lua`

- [x] 2.1 Register `on_built_entity`, `on_robot_built_entity`, `on_space_platform_built_entity`, `on_player_mined_entity`, `on_robot_mined_entity`, `on_space_platform_mined_entity`, `on_entity_died`, `on_marked_for_deconstruction`, `on_cancelled_deconstruction`, and `on_entity_cloned` with exact Factorio `LuaEventFilter` tables derived from canonical TC entity/pad/ghost/native-carrier names while keeping `script_raised_*` unfiltered; verify lifecycle, blueprint, monitor deconstruction, and computer-undo fixtures pass in base and Space Age.

## 3. Compact `api-reference.lua`, lazy `help.text`, and cached Reference search

- [x] 3.1 Update `tools/api_reference.py` to emit compact Lua identifiers and quoted single-line strings for `scripts/ui/api-reference.lua`, regenerate `scripts/ui/api-reference.lua`, and verify `tools/test_player_docs.py` and `tools/player_docs.py --check` pass with reduced file size and identical Lua data.
- [x] 3.2 Make `scripts/ui/help.lua`'s combined `text` lazy and add a module-local lazy lowercase search index in `scripts/ui/editor.lua` so Reference filtering no longer lowercases the corpus per keystroke; verify with `tests.editor_contract` and `tests.player_documentation` smoke runs.

## 4. Modularize `registry.lua`, deduplicate maintenance drain and validators

- [x] 4.1 Extract `scripts/scheduling-store.lua` (ready rotation list, binary min-heaps, and shared sorted-array ordered-index helpers) and `scripts/runtime/validate.lua` (shared plain-table/fields/dense-array/arity validators) and rewire `scripts/registry.lua`, `scripts/network.lua`, `scripts/services/peripheral.lua`, `scripts/services/logic.lua`, `scripts/monitor-presentation.lua`, `scripts/services/kv.lua`, `scripts/services/modem.lua`, and `scripts/services/configurator.lua`; verify with unit and headless contract suites.
- [x] 4.2 Invert `registry.monitor_changed` to a registered observer hook installed by `scripts/monitor-presentation.lua`, and track `rec.bound_units` in `scripts/registry.lua` so `unbind_child`, `replace_physical`, and `remove` run in `O(children)` without scanning `pairs(root.entities)`; verify with `tests.lifecycle_engine` and `tests.monitor_demand_engine`.
- [x] 4.3 Add `scheduler.drain_clock` in `scripts/scheduler.lua` and replace the duplicated maintenance-clock drain/rollback loops in `scripts/lifecycle.lua`, `scripts/device-art.lua`, `scripts/scheduler.lua`, and `scripts/services/kv.lua`; verify with `tests.kv_engine`, `tests.lifecycle_engine`, and `tests.scheduling_contract`.

## 5. Runtime and modem hot-path optimizations

- [x] 5.1 Flatten the nested `xpcall` + `pcall` boundary in `scripts/runtime/environment.lua` into a single protected service boundary preserving exact charge order, fatal-control escape, poison checks, and `string` metatable restoration; verify with `tests.runtime_contract`, `tests.shell_contract`, and `tests.runtime_scaffold_engine`.
- [x] 5.2 Maintain synchronized `modem_subscribers` and `modem_channels` indexes in `scripts/services/modem.lua` (updated across subscribe/unsubscribe/cleanup/open/close/scope-reset/removal) so `transmit()` skips unsubscribed computers and non-matching channels while keeping full red/green wire-authority verification on candidate computers; verify with `tests.modem_engine` including cold reload.

## 6. Integration validation and PR delivery

- [x] 6.1 Refresh `Reviewed-source` in `proposal.md` after final implementation review and verify `python3 tools/player_docs.py --check --change refactor-mod-architecture-and-runtime-hotpaths` and `python3 -m unittest discover -s tools -p 'test_*.py'` pass cleanly.
- [x] 6.2 Build both default release and `--include-tests` archives outside the checkout, verify release ZIP excludes `tests/`, `docs/`, and `openspec/`, and run Factorio 2.1.23 headless verification (`tools/smoke.py` across affected fixtures + `tools/monitor_animation.py` for `four-walls` and `mixed`) in both base and Space Age.
- [ ] 6.3 Commit all changes on the feature branch, push to origin, and open a pull request summarizing the changes and exact local verification results.

## Workflow follow-up

- Archive the change with `/openspec-archive-change` after PR review and merge requirements are satisfied.
