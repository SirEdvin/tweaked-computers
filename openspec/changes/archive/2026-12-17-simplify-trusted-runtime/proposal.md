# Proposal

## Why

Native Lua already trusts the author, but a full inbox stops healthy automation and a loop can prevent access to the editor. Protect saves and devices at their boundaries, and give players a way back into a stalled factory.

Headless Factorio 2.1.23, base and Space Age, revision `3a6e0ad`:

| Probe | Current result | Isolated change or control |
| --- | --- | --- |
| Write/read a nested table with 256 numbers | Four copied graphs | Borrowing the input gave three. Both charged 9,993 work units and retained independent state. |
| Activate another program with 64 idle runs | `E_CAPACITY` | Zero ready computers. No higher-capacity build tested. |
| Red circuit read fixture | 277 work units at 64 signals | 277 at 1,100 signals. These units do not measure heap or elapsed time. |

Evidence: `/home/siredvin/artifacts/tweaked-computers/2026-12-15-trust-review-3a6e0ad-3J2hTC/` (`trust_review.lua`, `review/`, `circuit_with_data/`). No performance gain claimed.

## What Changes

- **BREAKING** Require a fresh save. Reject prior storage without conversion or deletion. Remove obsolete compatibility code, including the inert power event.
- Offer startup Recovery Mode through the existing local editor. Suspend rather than stop. Retain unaffected work and support selective repair without executing guest code.
- Allow native guest methods, patterns, deterministic math, control flow, local literal configuration and guest metatables. Keep explicit state, protected host access and native execution risks.
- **BREAKING** Admit ready work fairly, not by running population. A started callback has its own hard host allowance. Charge the shared budget even when the last callback exceeds it.
- **BREAKING** Reject only the incoming event on backlog overflow. Preserve the running computer and report losses durably.
- **BREAKING** Replace overlapping shape caps with aggregate accounting. Keep parser, depth, ownership, native and save checks. Avoid redundant intermediate copies.

## Capabilities

### New Capabilities
- `runtime-recovery`: Synchronized pre-dispatch suspension, local repair and safe resumption.

### Modified Capabilities
- `computer-runtime`: Scheduling, resources, event loss, helpers, ownership and retired event support.
- `program-source`: Configuration literals, native syntax and compiler acceptance.
- `console-shell`: Trusted commands, aggregate retention and deferred admission.
- `program-editor`: Recovery controls and visible loss history without a remote manager.
- `device-lifecycle`: New-save boundary and safe rejection of earlier formats.
- `kv-database`: Aggregate database storage, transfer and readback.
- `logic-handler`: Observation continuity across recovery and dropped deliveries.
- `radar-modem`: Independent loss per recipient and aggregate transport.
- `dashboard-interface`: Nonfatal click pressure.
- `monitor-graphics`: Aggregate call capacity instead of an entry count.
- `recipe-searcher`: Complete results within the revised Data contract.

## Impact

Changes the compiler, scheduler, storage, editor, device producers, generated limits, both reference outputs, fixtures and packaging. No new dependency, interpreter, remote control surface or general quota settings. Recovery cannot interrupt a running callback. Back up the old save and matching mods before switching versions.

## API Impact

Status: changed
Reason: Native helpers, retention and work accounting, overflow, supported events and limit maps change.
Compatibility: Breaking. Start a new save. Port source manually. Remove reads of retired fields and registrations for power_restored. No aliases, old storage readers or automatic migration.

| Canonical path | Disposition | Removed identities |
| --- | --- | --- |
| api/common.d.lua | modified | - |
| api/computer.d.lua | modified | - |
| api/events.d.lua | modified | TC.PowerRestored, TC.PowerRestored.name, TC.PowerRestored.outage_start_tick, TC.PowerRestored.restored_tick |
| api/factoriopedia-interface.d.lua | modified | - |
| api/generated/limits.d.lua | modified | TC.Limits.active_computers, TC.Limits.console_entries, TC.Limits.data_nodes, TC.Limits.handler_names, TC.Limits.peripheral_call_entries, TC.Limits.shell_bindings, TC.Limits.shell_nodes, TC.Limits.shell_pending_entries, TC.Limits.source_nodes, TC.Limits.source_tokens, TC.Limits.state_entries, TC.Limits.string_bytes, TC.Limits.table_entries, TC.ModemLimits.data_nodes, TC.ModemLimits.message_nodes, TC.ModemLimits.string_bytes, TC.ModemLimits.table_entries, TC.KVLimits.keys, TC.KVLimits.key_bytes, TC.KVLimits.value_bytes, TC.KVLimits.hash_bytes, TC.KVLimits.hash_fields, TC.KVLimits.total_hash_fields, TC.KVLimits.peripheral_call_entries, TC.MonitorLimits.peripheral_call_entries, TC.ConfiguratorLimits.configuration_nodes |
| api/globals.d.lua | modified | - |
| api/kv-database.d.lua | modified | - |
| api/logic-handler.d.lua | modified | - |
| api/modem.d.lua | modified | - |
| api/production-statistics.d.lua | modified | - |
| api/recipe-searcher.d.lua | modified | - |
