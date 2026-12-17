# Design

## Context

See `proposal.md` for the measurements and scope. The mod already runs native text with a restricted environment. `compiler.lua` validates declarations and reuses a run's scaffolding. `scheduler.lua` drives a retained ready ring and deadlines. `admission.lua` currently charges preparation and running calls against the same hard balance. The activation scan, admission table and independent compiler cache all depend on the same population constant for different reasons. `computer.publish_event` currently retires the recipient at capacity.

## Goals / Non-Goals

Keep the code that protects simulation state, device ownership and recoverable player data. Make progress and data loss predictable for returning programs. Change existing owners rather than add another scheduler, permission layer or serialization framework.

No instruction hook, VM, preemption, temporary heap control, hostile-code guarantee, live emergency button, global device manager, migration engine or compatibility mode. No new network authority, native object access, transactional callback rollback or performance promise.

## Decisions

### 1. Gate execution at startup, not by rewriting every run

Use one synchronized boolean startup setting, `tc-recovery-mode`, off by default. A runtime toggle cannot help once a callback stops returning. Check storage format before `control.lua` runs any initializer, device adoption, repair or upgrade. On a supported configuration change, reconcile only current-format records. Never mutate state or evaluate source on load.

    supported save --> recovery? --yes--> maintain world and editor only
                            |                      |
                            no             repair, save, disable, reload
                            |                      |
                            +<---------------------+
                            |
                    reconcile live authority --> normal ready rotation

Do not change running to stopped for suspension. Gate the scheduler before consuming ready identities or deadline records. Gate producer entry points too: GUI clicks, display changes, peripheral notifications, signals, timers, messages and Console submission. Preserve the existing queue and command records; do not generate or count suppressed traffic. Keep destruction, expiry, ownership checks, world rendering and authorized editor actions alive. Split mixed phases by purpose rather than skipping every tick hook.

At the first synchronized opportunity clear transient effects through the existing ownership index, checking generation, channel and last writer immediately before cleanup. Include shell writers. Retain failures visibly and bar unsafe resumption until resolved. Never restore an old bank. Preserve registrations but mark surviving observations for reconciliation against live values once normal sampling resumes. No historical sample buffer. A due interval advances to the first future aligned deadline, even after a drop. Revalidate live sessions and bindings before dispatch. Existing empty, stale and removed identities cannot acquire new authority by position.

Reuse Editor and Maintenance. Show suspension independently from run status. Save changes only the saved revision. Run/Apply validates before retirement, creates one generation and queues at most one declared start without executing it. Explicit Stop and successful Apply retain normal targeted shell reset semantics. Confirmed Reset Shell can discard a bad command alone. Reset State still needs confirmation and a stopped computer. No blanket restart or global clearing when the setting changes.

### 2. Keep the parser for declarations and diagnostics, not a second language

Keep the pinned parser, source locations, text-only native load and lexical validation. Accept top-level local literal syntax recursively; reject lookups, computed keys, calls and side effects before evaluating a chunk. Require unique, non-reserved declaration bindings and at least one export. Locals follow Lua visibility. Recreate the declaration environment for each callback; only explicit state and documented storage cross invocations. Reuse the validated chunk, never the constructed table, closure, principal or proof. Use the same body rules for Console without making it a saved declaration document.

Distinguish field names and labels from lexical bindings. Let native Lua validate jumps and evaluate method receivers once. Do not silently strip a receiver from a protected API call. Keep source bytes, parser nesting, compilation charges and native limits. Delete extra token, syntax-node, export and ordinary name ceilings; retain counts only where they price actual work. Derive retained exports from the exact validated source, not a trusted serialized executable. Bind scaffolds to identity, run, source and compiler version. Evict on retirement. Give the separate validation cache its own private eviction size, not a limit on active programs. Cold peers reconstruct paid scaffolds once without changing synchronized charges.

Use the reviewed `api/globals.d.lua` here for the exact helper set. Verify candidate math functions on both engines before exposing them; never substitute a host library fallback. Preserve raw iteration for pairs/ipairs. Support native generic iteration, patterns and guest method calls. Preserve safe formatting, guest error identity and hidden string members. Pattern functions, replacement functions, comparators and metamethods run in guest scope. Restore the preceding string scope on every return or error, including fatal controls. Keep the fatal marker private and sticky through nested calls.

Separate a mutable guest table from plain transport data in `environment.lua`. Permit raw and table operations on guest tables, never on facades, private tables or namespaces. Install a raw shallow copy of metatable fields after rejecting `__gc` and `__mode`; reject protected or foreign inputs. Return a detached shallow view or the protection value, respecting `__metatable` even when false. This differs from native alias identity but prevents late changes through aliases. Preserve nested references for method tables. Do not invoke guest conversion, indexing, length, comparison or iteration hooks during host validation, publication, cleanup or diagnostics. Reject nested metatables before traversal. Do not expose debug, loaders, GC, shared randomness or arbitrary globals.

### 3. Admit starts fairly and charge actual work

Remove the active scan in `computer.activate`, the corresponding per-tick machine count and all validation dependencies on that count. Retain physical registry, session, work and device limits. Create ledger records only for touched identities; discard on tick advance, not on Stop, reload or reconfiguration. Preserve one item per computer per tick, FIFO, class alternation and the retained ready cursor. Freeze eligible identities before dispatch. Do not move an unserved suffix behind new work. Rotate first opportunity deterministically across returning computers, including after partial maintenance admission. Never scan sleeping computers to find work.

Let H be `host_work_per_tick`, M the effective maintenance reservation and S the shared non-maintenance debit. Keep the existing protection for maintenance already spent when settings decrease. The start ceiling is `max(0, H - max(M, maintenance_spent))`. Keep the separate per-computer compilation budget. Charge source, reconstruction, command preparation and accepted prefixes to S. Refuse a new start at exhaustion. Defer a fitting but temporarily blocked preparation without consuming its item; fail a prefix impossible even with fresh allowances. If successful preparation used the last shared unit, its invocation is already admitted.

At the existing consume-before-entry point in both modes, switch that context to an individual allowance of H minus M. Include API calls, output and shell publication. Each accepted charge debits both balances, even past the shared start ceiling. A refused unit changes neither published data nor the debit. Individual exhaustion is fatal `E_BUDGET`; never replay a started invocation. A shared overrun closes further starts for that tick, even across a settings change or cold reload. Do not spend maintenance on behalf of guests. Reserving the entire allowance per start would serialize cheap callbacks; using the remaining balance would still fault innocent neighbors.

Use the same phase rules in direct reservations, bound fast paths and charge replay. Clamp negative shared availability to zero. Persist actual totals, not a clipped balance. Validate total and machine work against the sum of the maximum shared ceiling and one maximum invocation, not the old single-setting maximum. Keep compile bounds and safe integer arithmetic. Check exact-ceiling, one-unit excess, changed settings, warm cache, cold load and same-tick reset parity.

### 4. Separate queue pressure from failure

Keep the existing per-computer entry and byte limits. In the shared publication path, try a legal timer or resize merge before allocating a slot. Check the net byte delta before changing a queued record. If it cannot fit, refuse the incoming delivery only. Give a simultaneous slot and byte failure one reason (entries first). Do not roll back earlier effects, advance a sequence twice, lose the old item or retire the recipient. Keep invalid input, authorization revocation, impossible sampling and request-wide preflight failures distinct.

Keep per-event, per-reason totals and unsummarized deltas on the physical record. Bound keys to supported event kinds and the two capacity reasons. Saturate at the exact integer limit with an explicit saturation indication. Show totals in Maintenance. On first loss schedule a bounded warning via existing due work; combine further losses, at most one warning per affected computer per 60 simulation ticks. Clear pending deltas only on successful append. No new periodic scan, guest event or recursive warning. A warning failure must not fault the program.

A dropped one-shot is spent. Advance recurring timers on their original schedule. Advance a successful Logic observation independently of notification acceptance; the next delta starts at that sample. Native graphs remain complete outside generic payload charging. For modem fan-out, complete global preflight before any publication, then process every recipient independently. Audit all callers for assumptions that a failed append invalidates the run. Console submissions and activation are explicit requests, not lossy notifications.

### 5. Bound owned data once

Keep `runtime/data.lua` as the ordinary Data traversal. Reuse its measurement and copying semantics rather than a second shape policy in `environment.lua`. Retain positive costs: container 16, number or array index 8, boolean 1, string or string key 8 plus byte length. Key/index cost includes the entry. State starts at 16; add key length plus 16 and the encoded value per binding. Replace by subtracting the old contribution before checking the new aggregate. Count repeated subtrees per stored occurrence. Validate integer and dense indices by count and maximum, never by iterating to an untrusted maximum. Stop before exceeding allowed depth, capacity or work. These are logical bytes, not measured Lua heap use.

Use one raw validated borrow for synchronous read-only input when no guest re-entry can change it. Copy once when acquiring ownership. Hand a mutable output directly to a guest only if it is detached and exclusively owned. Otherwise copy at release. Test input mutation after return, result mutation, multiple consumers, errors and stale handles. Do not apply plain tree semantics to native circuit observations or shell graphs.

Keep iterative shell encoding with stable reference IDs and charged edges, including cycles. Check graph depth by first discovery from the root, never by recursive expansion of aliases. Charge binding descriptors and scalar keys. Use the same encoder weights on readback. Charge output and pending command metadata even with no text, including attribution and identities. Remove stale count-based work reservations. Keep ordered history eviction and refuse a submission without dropping its draft.

For KV, include key bytes, positive entry and type overhead, deadline metadata, hash containers and each field/value pair. Reserve deadline space per key so expiry changes cannot strand full content. Keep call arity, live bytes and snapshot bytes independent. Price complete candidates after logical expiry, never partial writes. Demonstrate that maximum accepted live data fits snapshots, inspection and full readback. Verify the same property for computer state, source transport, blueprint and undo paths. Keep service-specific fields, rendering limits, result counts, topology and native domains. Do not replace removed count caps with hidden per-string checks in adapters, projections, editor tools or generators.

### 6. Public contract and release boundary

The proposal inventory and full change-local declarations are the review surface. Remove `power_restored` from registration and event unions. Remove the following identities without aliases:

- `TC.Limits`: `active_computers`, `console_entries`, `data_nodes`, `handler_names`, `peripheral_call_entries`, `shell_bindings`, `shell_nodes`, `shell_pending_entries`, `source_nodes`, `source_tokens`, `state_entries`, `string_bytes`, `table_entries`.
- `TC.ModemLimits`: `data_nodes`, `message_nodes`, `string_bytes`, `table_entries`.
- `TC.KVLimits`: `keys`, `key_bytes`, `value_bytes`, `hash_bytes`, `hash_fields`, `total_hash_fields`, `peripheral_call_entries`.
- `TC.MonitorLimits`: `peripheral_call_entries`.
- `TC.ConfiguratorLimits`: `configuration_nodes`.
- `TC.PowerRestored` and its `name`, `outage_start_tick` and `restored_tick` fields.

During apply, reconcile reviewed definitions into canonical `api/`. Update runtime constants, `tools/limit_docs.py`, generator inputs and export discovery. Regenerate limits with real source provenance, then regenerate the player reference and in-game Reference. Do not promote the projected header. Behavioral spec synchronization and archiving never update canonical declarations. Preserve the implicit API family 1; compiler format 4 and storage format 2 identify this incompatible cutover, not backward compatibility.

## Risks / Trade-offs

- [Native loop or temporary allocation stalls Factorio] → Use trusted programs only. Back up saves. Recovery requires restarting with the setting enabled; it cannot save work since the last usable save.
- [A final invocation overruns shared work] → Bound it independently, retain the overrun and measure delayed neighbors. Work units cannot guarantee UPS or heap safety.
- [Event loss hides a transition] → Keep durable counts, warn and document rereading current state. Do not promise reliable messages or one-shot delivery.
- [Suspension changes factory outputs] → Show the warning before repair. Clear only transient owned effects. Resumption cannot reconstruct missed events or undo world changes.
- [More active programs increase retained memory] → Retire scaffolds eagerly, keep sleeping paths idle and measure many distinct programs. Never increase production budgets to pass a fixture.

## Migration Plan

Deliver as one breaking release. Publish the backup, new-save and manual source port instructions before activation. Reject prior roots before initialization, even in recovery. Do not convert old storage, preserve dormant compatibility handlers or rewrite historical evidence. Test a new world, normal reload, both recovery transitions and unsupported input separately. For rollback, restore the original mod set and matching untouched save together. Do not load a new-format save with the old mod.
