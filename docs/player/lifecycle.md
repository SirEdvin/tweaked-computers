# Moving, copying and preserving data

Mine or rotate the whole body, not an owned role port. Mining produces one logical
item. Helpers have no drops. Rotation retains identity and role wires. Destruction
is data loss, not an alternative to mining. Back up saves before upgrades or repair.

Only Drone Stations need electricity for drone work. Storage remains available without electricity. Native radar/speaker power is
separate and still checked when used. Targeted lifecycle events activate repair.
Silent geometry/scope changes use staggered observations within the existing
60-tick topology envelope. Calls reject invalid bindings immediately rather than
trusting an earlier observation. Settled clone/undo work does not keep polling,
and ordinary load preserves pending maintenance without restarting programs.

## Upgrading to trusted native Lua

**From 0.1.25:** Back up the complete save and the matching mod set.
Install 0.1.26. Load a copy of the save. The mod adds an empty fleet.
For rollback, restore the original save with the matching mod set.

**From versions before 0.1.25:** Start a new save. This build requires storage version 2 and compiler version 4.
The public API version stays at 1. The admission ledger version stays at 2.
The mod does not convert saves from versions before 0.1.25 or obsolete blueprint prototypes.
An unsupported save format prevents the game from loading. It is not a program fault.

1. Before installation, back up the complete save and the matching mod set.
2. Use the original mods to open a separate copy of the old save.
3. Copy the source text of each trusted program to a file outside the game.
4. Install the new mod.
5. Start a new save.
6. Paste the source into the editor of a new computer.
7. Remove registrations for `power_restored` and references to obsolete limit fields.
8. Check the device names and wire connections in the new factory.
9. Select Validate.
10. Correct each error before you select Save.
11. Select Run/Apply only when the program can safely control the factory.

This procedure transfers only source text. It does not transfer state, pending work or Console bindings.
Run only trusted source in saved programs and Console.
An infinite loop can stop the game. Temporary Lua values can use all available memory.
Stop cannot interrupt code that does not return control to the host.
Source validation, API authority, and retained-data limits still apply.

Ordinary load does not execute player source or change authoritative state.
The mod keeps active source separate from saved source that you did not apply.
It keeps run IDs, deadlines, queues, shell graphs and spent credits. It does not repeat startup or completed effects.

For rollback, restore the original save with its matching mod set.
Do not open the new save with the old mod.

## Lost events and cancellation

A full event queue rejects the new delivery. The computer keeps its program, earlier events and outputs.
The host does not try the delivery again. Other registrations can still receive the event.
Check **Maintenance** for counts by event name and limit (`entries` or `bytes`).
The Console combines warnings at intervals of at least 60 simulation ticks.
Read the current device state after a loss.

**Stop** and a successful replacement cancel work for the old run. Cancellation does not increase the loss counts.

| Event | Delivery and cancellation |
| --- | --- |
| `start` | A new run starts with an empty queue. The host adds `start` only if you declare it. A reload does not add another `start`. |
| `timer` | A lost one-shot expires. A recurring timer keeps its schedule. `computer.cancelTimer` removes the deadline and queued deliveries. |
| `peripheral_attach`, `peripheral_detach` | A lost event does not reverse a connection change. `computer.off` stops future deliveries for the registration. |
| `monitor_resize` | If a larger update does not fit, the earlier event stays in the queue. `computer.off` stops future deliveries for the registration. |
| `monitor_touch`, `modem_message` | The host does not repeat a lost touch or message. `computer.off` stops future deliveries for the registration. |
| `signal_changed` | The next comparison uses the last successful sample, even after a loss. Logic `unsubscribe` also removes queued events for that subscription. |
| `dashboard_click` | A lost click does not stop the program. Dashboard `unsubscribe` also removes queued clicks for that subscription. |

## What survives?

| Transition | Computer | KV database | Monitor | Logic output / factory settings |
| --- | --- | --- | --- | --- |
| Save/load | Saved + active source, state, identity, timers/registrations/queue preserved. No startup replay. | Contents and absolute deadlines preserved | Complete model/settings/identity preserved | Valid bank/owner preserved. Native target settings preserved. |
| Save edited source | Saved revision changes. Active run/state unchanged. | Unchanged | Unchanged | Unchanged |
| Run/Apply | New generation. State persists. Old work canceled. | Unchanged | Image remains | Old run's still-owned bank clears. Target settings remain. |
| Stop/fault | Source/state/logs remain. Run work canceled. | Unchanged | Image remains | Still-owned bank clears. Target settings remain. |
| Custom-device electrical cycling | Continues without a pause, cancellation or electrical resync | Deadlines continue with simulation | Retained image/model | Still-owned bank retained. Target settings remain. |
| Lost/invalid physical binding | Active calls refuse. Existing non-power invalidation cleanup applies. | Contents/deadlines retained | Unavailable presentation hidden, model retained | Fail-safe current-owner cleanup. Surviving target settings remain. |
| Native radar/speaker electrical loss | Native operations/receiver eligibility refuse. Channels remain. No missed-traffic/audio replay. | Unchanged | Unchanged | Custom output unchanged. Native behavior retained. |
| Mine/re-place | Plain hardware: new blank stopped identity, empty state/source and no label | Tagged contents/deadlines. New identity. | Tile settings retained, new blank grouping | New logic bank zero/unowned. Surviving targets unchanged. |
| Native undo of removal | Pre-removal saved source/label/state and different formerly active recovery source. New stopped identity, no run work. | Existing item policy | Existing item policy | Old output ownership and earlier factory effects are not restored |
| Blueprint / clone | Saved source/label, new stopped identity, empty state/work | Empty | Applicable settings, new blank model | Zero/unowned. Configurator keeps no old target list. |
| Destruction | That device's committed data destroyed. Old player drafts remain recoverable. | That physical database's data destroyed | Display regrouped/removed | Bank removed/cleared. Surviving targets unchanged. |

Computer and KV items keep their existing single-item stack size. Monitors keep
50-item stacks. Computer items carry no computer source, label or application
state. **Ordinary pickup and replacement loses the removed computer's contents.**
Use source-only blueprints/clipboard copies for reusable programs, or native undo
for a qualifying removal. Unsaved per-player drafts remain separately recoverable,
tied to their old identities. A new body never silently adopts an old draft.

KV whole-key expiry uses absolute simulation ticks even while the tagged item is
carried. Replacing it never renews TTL. Only the actual consumed material item
carries contents. A blueprint, ghost tag or clone does not duplicate the database.
Unknown or malformed KV or monitor item formats cause placement refusal and a refund of the original material item.
They do not silently create an empty device. Unsupported retained formats
remain inert/guarded for recovery, not truncated or reset. Do not manually delete
retained data to bypass this protection.

Monitor material items retain scale, palette, text/background colors and blink,
not an obsolete merged image or cursor. Ordinary save/load, unlike mining, keeps
the complete display model. See [monitor identities](api/monitor.md#geometry-identity-and-power).

## Dashboard items and configuration copies

Dashboard mining produces one tagged item. It keeps the accepted layout, rolling
sample order and latest duration-bar dataset, including metadata at full admitted
capacity. Replacement has a new identity and no old subscriptions, viewers or
render resources. Blueprints/clones copy definitions with empty charts. Settings
copy onto an existing Dashboard preserves only its own compatible chart history,
never the source's samples. Invalid snapshots refuse placement without truncation
or a silently empty replacement.

Removal of `factorio-charts` preserves those contents and item restoration. Base
labels/buttons still work and chart regions show unavailable. Reinstalling it
restores chart presentation without replaying producer startup. This is **not** a
guarantee that a downgrade to a main mod version without Dashboard prototypes
preserves the device. Restore the complete backup and matching archive instead.
See [Dashboard windows](dashboard.md).

## Undo and redo

Ctrl+Z of an eligible player removal, or a completed player-marked robot removal,
restores a native ghost. Supply a computer item or let a robot construct it. Saved
source, label and explicit state come from immediately before removal, even if
edited after the deconstruction mark. The restored computer is **stopped with a
new identity**. No startup, timers, callbacks, subscriptions, Console session or
old output ownership resumes. If saved/active source differed, Maintenance can
review/copy the formerly active source into a draft without executing it.

Undoing a mark before removal only cancels the order. It does not reset or stop
the live computer. Repeated native undo/redo and cold saves retain the applicable
snapshot while its native history or original ghost remains valid. Copying a
restoration ghost still copies only saved source/label, not state or undo authority.
History expiry, discarded history and cancelled ghosts are **not permanent backup**.
Old native history created without a snapshot cannot retroactively recover data.
Refusal preserves the snapshot in valid history/ghost and reports failure instead
of publishing a blank successful restoration. Do not delete that recovery ghost.
If even the recovery ghost cannot be allocated, the exact inert, non-mineable body
retains the payload for host repair. Keep that body, save and diagnostic.

## Compatibility break and rollback

Old `tc_computer` item contents are ignored on use, whether valid, malformed or
unsupported. There is **no legacy item import or item-data recovery**.
For rollback, use the original save and the matching mod set together.
A change of mod version alone cannot restore lost item contents.

## Marking a monitor for removal

Use the deconstruction planner on the visible monitor body. Marking/cancelling
keeps the current cells, cursor, palette, scale and merged identity. It does not
reset the display. Only actual robot mining/removal changes topology and invokes
normal split/resize rules. You can cancel one tile before removal without losing
the image. Electrical cycling has no effect on custom monitor presentation.

The renderer puts content below native world feedback rather than drawing a
custom removal symbol. Native red-X visibility while the display changes is
still a user-owned graphical check for this alpha. Headless state tests alone do
not establish it. See the [integrated playtest](editor.md#integrated-redesign-playtest).

## Blueprint disclosure and copies

Blueprints include saved source and labels, which may contain private literals.
The blueprint description discloses source inclusion. Inspect source before
sharing. Remove private source before sharing. State, KV contents, active source/run, subscriptions, outputs and managed
target IDs are not embedded.

Network blueprint wires attach directly to the device. Owned auxiliary socket ghosts preserve their separate role wires through rotated native revival. Building
the body adopts/revives its exact helpers without consuming extra device items.
Hidden port tokens are not craftable supplies. Never build ports independently.
Unowned helper remnants are removed instead of becoming usable peripherals.

Settings copy stops the destination computer, copies saved source/label and advances
its revision, but **retains the destination's existing state**. It does not copy
the source computer's runtime/state. Monitor settings copy changes that selected
group. KV data and old configurator target settings are not copied by a peripheral
settings operation. Clones, unlike settings copy, start with empty computer state.

Force changes/merges revoke old authority and stop affected computers without
clearing data. Surface deletion/clearing retires that surface's devices and helpers.
Cross-surface cloning is a fresh identity, not a same-ID teleport guarantee. IDs
never silently retarget a newly placed body at the same coordinates.

Applied configurator settings are native factory settings. Stop, disconnection or
configurator removal does not undo them. Player edits apply until another explicit
program write. For safety, configure target machines to stop on absent output
where appropriate. Signal cleanup is not a factory-wide rollback.
