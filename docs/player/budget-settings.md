# Adjusting shared work budgets

Open **Settings → Mod settings → Map** to change the three runtime-global
budgets below during play. They apply to every player and computer in the
save. A map restart is not necessary. The table lists defaults. computer.getLimits()
returns the current effective values in a defensive copy.

| Setting | Limit key | Default | Allowed range |
| --- | --- | ---: | ---: |
| Compilation work per computer per tick (`tc-compile-work`) | `compile_work` | 1250000 | 1–100000000 |
| Shared host work per tick (`tc-host-work-per-tick`) | `host_work_per_tick` | 5000000 | 200001–1000000000 |
| World maintenance work per tick (`tc-maintenance-work-per-tick`) | `maintenance_work_per_tick` | 200000 | 200000–100000000 requested |

These settings limit host work, not ordinary Lua execution or temporary memory.
**Run only trusted code.** An infinite loop can stop the game.
Temporary Lua values can use all available memory. Stop cannot interrupt code that does not return control to the host.
The former execution-work and guest-allocation settings are removed.

### When a callback can start

The shared start threshold is the host setting minus the effective maintenance reservation.
If maintenance already used more units in this tick, subtract that larger amount instead.
Validation and preparation use shared units. Source work also uses the computer's compilation allowance.
Idle programs need no dispatch slots. The mod does not limit the number of running programs.

The scheduler delays preparation if earlier work leaves too few units. The item keeps its position.
Accepted charges stay in the total. Preparation fails if it cannot fit a fresh allowance.

After preparation, each callback or Console command gets the full host setting minus effective maintenance.
This individual allowance includes API calls, output and Console value storage.
This rule applies even if preparation used the last shared unit.
The runtime also adds each accepted charge to the shared total.
Thus, actual charges can exceed the threshold. The threshold is not a hard limit on total work per tick.
When an invocation exhausts the shared allowance, no more invocations start in that tick.
A settings change, reset or reload cannot reopen that tick.

With the defaults, the start threshold is 4800000 units. A callback can start with 100 shared units left after preparation.
If this callback uses 300 API units, the total is 4800200. Maintenance keeps its 200000 units.

Individual exhaustion causes a fatal `E_BUDGET`. The refused operation has no effect.
The runtime does not repeat completed operations. These settings cannot interrupt a Lua loop.
Higher budgets can reduce UPS. They do not control the frame rate.

### Maintenance and shared headroom

The effective maintenance ceiling is `min(requested maintenance, host_work_per_tick - 1)`.
The requested setting stays unchanged. An increase in host work can make more of it
effective. This never increases the shared host setting. At least one guest unit
remains. But one unit cannot run a useful callback. Choose host headroom for
your actual source preparation and API work, in addition to maintenance.
Maintenance covers discovery, physical validation, signal sampling, timers, notifications and
monitor preparation, publication and retirement. More maintenance can reduce guest
headroom. It does not automatically increase callback or monitor capacities.

This alpha does not support values below 200000. The renderer
keeps its 60000 baseline reservation, alternating adaptive reservations up to
160000 and its separate 160000 whole-commit ceiling. The existing floor
preserves baseline service opportunities for indivisible topology work outside rendering.
A lower floor needs separate feasibility measurements and reconciliation, not
only a smaller integer setting. Larger settings do not increase render commits.
The 100000000 upper bound is a provisional configurable-work safety ceiling,
not a measured CPU allowance or recommendation.

Live changes keep both ledgers, world and guest state, and the frozen render
reservation. Even a previously captured maintenance callback reads the live
ceiling. No credit is refunded. After a decrease, guests cannot reuse spent maintenance credits.
After an increase, maintenance cannot reuse guest credits.
If host work decreases below combined spending, that spending stays unchanged.
The runtime refuses further charged work until a later tick or sufficient increase.
The decrease cannot undo earlier effects. A saved spent count above the current ceiling is valid.
Admission stays refused on same-tick reload. Paid reconciliation and on_load mutation
are not necessary. Ordinary synchronized admission resets counters only on a new tick.
