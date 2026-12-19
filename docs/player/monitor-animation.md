# Bounded 30 Hz monitor animation

The paste-ready program is `examples/smooth-sine-chart.lua`. The connected-line
example ships with 0.1.7, including the runtime/presenter optimizations and the
unchanged fivefold default live budgets introduced in 0.1.6. Older published
archives keep their original example. Do not assume that their performance matches.

## Connected subpixel line

The chart uses the monitor's existing 2×3 mosaic glyphs (bytes 128–159), rather
than drawing `*` markers. Each character cell carries six square subpixels with
two colors, using the same basic encoding idea as Pixelbox-style renderers. When
the sixth subpixel is foreground, the encoder complements the mask and swaps
foreground/background colors. No additional font, library or rendering API is
required.

Adjacent sine samples are joined with vertical spans, so steep sections do not
leave gaps. The top row remains readable text. The remaining area has twice the
character width and three times the character height in subpixels. A gray
horizontal axis yields to the green curve in cells where they intersect, keeping
each cell within the two-color limit. This is a connected pixel line, not vector
anti-aliasing or a guarantee of smooth real-time motion.

Only occupied curve cells are encoded. There is no dense pixel canvas. The program generates rows
once per grid size. It caches their text **and both color strings**.
Thus, it cannot mistake a color inversion for an unchanged row. To use the program, replace
the editor document with the complete example. Select Validate. Select Save. Select Run.

## Producer and presentation

The chart samples one phase and updates every selected screen in the same
callback, every two simulation ticks. It generates rows once per distinct grid
size and only resubmits changed rows. A cheap cursor setter participates even
when rounding leaves a screen unchanged. Row caches assume this example is the
writer of the screen content. Monitor synchronization itself is not a write lock.

The model stores each row as three strings: text, foreground and background
digits. It tracks changed rows, not merely writes or cursor revisions. Identical
row writes copy nothing. A needed root copy is admitted before the first change.
Snapshots share the immutable row records and freeze a bounded copy of the dirty-row
set. Publication consumes only matching rows. Later writes and palette/clear epochs
remain pending.

Each visible row is two native text objects in the mod font `tc-term`: one for the
background runs and one for the glyphs. Preparation builds only plain row strings,
so a deferred or cancelled frame owns no native object. The publication tick writes
the new text of every changed row into its existing objects. Unchanged rows make no
native call. Full clear, scroll and palette changes rewrite every row of the same
objects. Geometry changes and saves from earlier releases create a new front, and
bounded retirement destroys the old one.

The 1024 preparation/retirement allowance now counts rows (`render_cells_per_tick`
keeps its name). The 160000 commit cap, object limits and retained-cell capacities
are unchanged. The maintenance default is still 200000. Its shared allowance is a
live [Map setting](api/limits.md#live-mod-settings).
Snapshots remain immutable, old frames remain visible until one fully admitted
publication, and no flush or new guest frame API is required.

Row text cuts the native objects of a 126×84 grid from about 21,000 to at most 170.
On one 6×6 wall at scale 0.5, the measured whole-scheduler mean fell from about
16–18 ms to 8 ms per tick. Small grids gain less. See the matched runs in the
[monitor performance investigation](https://github.com/SirEdvin/tweaked-computers/blob/main/docs/monitor-performance.md).

## Runtime costs

A private FIFO cache holds at most eight exact-source validated plans, each with
at most 32768 compilation charge records. It retains no AST, factory, environment,
guard or guest closure. Returned plan tables cannot mutate the private copy.
Warm compilation charges exactly the same units as cold parsing. A refused
replay charges the same accepted prefix, including shared-host exhaustion.
Cold processes reconstruct the proof normally without renewing saved credits.

Physical discovery/all-member availability proofs may be reused only within one
non-yielding callback. The reviewed monitor provider cannot change physical
connectivity or members. Other providers invalidate those proofs before their
method executes, even when it later throws. Every method still checks its active
run and resolved identity/generation. All original work charges still apply.
No physical proof survives into a later callback or cold process.

## Verification and limits

`tools/monitor_animation.py` wraps the exact packaged guest bytes in a test-only
module and runs the production scheduler in Factorio 2.1.23. One layout has four
6×6 walls at the script's scale 2. The mixed layout has 6×6, 3×6, 3×6 and 1×1 walls.
The layouts use cardinal rotations and real red/green wiring. Both base and Space Age are tested.
The real editor performs Validate, Save and Run without resetting same-tick
credits. An independent oracle decodes every plotted subpixel from the actual
glyph/foreground/background cells, checking the connected curve and axis against
the sampled phase. Native front values and visibility are also checked on every
sampled publication.

The gate requires 360 actual publication intervals per mode/layout, none above
two simulation ticks, after warmup. It includes the periodic rediscovery. A separate
process checks unchanged saved source/state/presentation/credits before resuming.
The fixture deliberately freezes scheduling while writing its snapshot, so the
artificial paused boundary separates measurement windows. Availability refusal and recovery
are also exercised. Scheduler CPU samples exclude fixture observation and world
setup but include cold reconstruction. Profiles are diagnostics, not CI timing
thresholds or client rendering measurements.

At 60 UPS, a two-tick publication cadence corresponds to 30 updates/second.
A slower simulation, client rendering, very dense grids, unrelated factory work,
other writers and larger numbers of active producers can reduce visible motion.
Historical 2.0.77 software-rendered base and Space Age clients displayed the
connected subpixel curves in actual window captures and native screenshots. An
eight-second base-client recording shows the animation. The older screenshot
equality and performance reports used star markers, not this new workload.
These shared-host checks do not establish steady real-time motion.
These 2.1 animation receipts are headless-only. Rendering, representative GPU-backed FPS and
multiplayer-client smoothness remain unverified on that engine.

The source checkout also includes `tools/monitor_performance.py` for serial,
matched sparse/full-row benchmarks and longer simulated soak runs. It reports
whole-scheduler timings, distinct image changes, retained-object ownership and
cold reload, rather than equating two-tick publication with acceptable CPU cost.
The performance changes ship in 0.1.7, not in the unchanged published 0.1.6 archive.

### Matched maintenance scenes

`tools/monitor_performance.py --scene zero|idle|one|all` selects one of these scenes:

- The no-monitor control
- 144 stopped/settled tiles
- One updating screen among four independent 6×6 walls
- The original four-screen producer.

`--workload sparse|full-blit`
selects changed-row or full-row submission. It does not change the image. All
scenes retain the same computer/bridge setup. The zero control removes only
monitor bodies/helpers. The idle scene stops its writer after warmup. The one
scene restricts the chart's selected references to its first discovered screen.
The other screens retain complete fronts without a continuous producer.

Run paired archives serially with identical scene, layout, workload, tick count,
engine and mode. Each run creates a separate-process cold boundary, rewarms, then
records exactly `--ticks` scheduler samples per requested content mode. Live tile
counts/physical availability and the expected running/stopped producer are checked outside the
timed scheduler call. Summary mean/median/p95/max are whole-scheduler Lua CPU,
not client FPS or a numerical pass/fail speed threshold. Instrumented structural
counters and phase attribution must be reported separately. Test-only payload
and guest hashes are in `provenance.json`. The input archive remains immutable.
`python tools/test_monitor_performance.py` checks scene plumbing, exact receipt
inventories and unchanged nonfixture payloads with mocked processes, not native
performance or cold behavior.

### Demand-driven maintenance and structural counters

Terminal methods still complete synchronously. Successful mutations wake their
existing singleton or selected lane. Repeated notifications share that lane's
bounded work entry. An admitted immutable frame finishes before later pending
writes replace it. Incomplete participation and known member outages suspend work.
New participation or live restoration activates it. Pending admission, preparation,
publication and retirement retain the existing fair cursors and budgets.
Getters do not wake rendering. Native cursor blink does not require a redraw.

Stable topology is not rediscovered each tick. The physical lifecycle observes
body/endpoint validity, ownership, geometry and scope once per actual tick,
then notifies changes. This is not cached permission. Actual calls, touch and
publication still prove fresh authority, including native changes in one event.
Generic monitor proofs and repeated status-name construction are skipped when
unchanged. Ordinary neighboring device families keep their existing paths.
Necessary circuit/path maintenance remains separately visible as residual work.

Run `tools/monitor_demand.py` with the same `--factorio`, `--archive`, `--output`
and `--mode` arguments as the other packaged wrappers. In a copied archive, it instruments
only topology/proof entry and native visibility assignments.
It installs observers before backend/authority capture. It verifies every other
nonfixture byte against the input. Do not use that instrumented ZIP for timings.
The registered `tests.monitor_demand_engine` also supports production-context
cold smoke directly, but full topology/proof/visibility acceptance uses the
instrumented wrapper. Host instrumentation guards are tested by
`python tools/test_monitor_demand.py`.

| Counter | Actual boundary observed |
| --- | --- |
| `observation` | Physical monitor observation visits, exactly 144 per measured tick |
| `topology` | Complete tile-signature construction, not an unused public wrapper |
| `full_proofs` | Availability proofs after the operation-local positive-reuse check |
| `presentation_proof_requests` | Presenter requests, including safe operation-local reuse |
| `connector`, `available` | Monitor endpoint/physical-availability checks, including necessary network/service work |
| `capture`, `frame`, `row`, `cursor` | Immutable capture and renderer preparation entry points |
| `native_create`, `native_retire`, `visibility` | Monitor object allocation, actual backend retirement and native visibility assignments |
| `clear_cell`, `art_create` | Retirement visits of cell fronts from earlier saves and separately classified status-art allocation |

The fixture checks settled/stopped, ordinary cold idle, outage/restoration, one
independent updating screen and four updating screens on actual scheduler ticks.
It checks physically available tile inventory and real producer progress, unchanged-peer
front identity, drained retained work and zero unnecessary passive presentation.
Separate native mutations exercise silent movement, rotation, force changes,
cross-surface clone/retirement and binding loss/restoration, preserving unrelated fronts. Same-event
proof probes are distinguished from subsequent actual-tick reconciliation.
The pinned engine does not support same-body surface teleport for combinators.
Cross-surface cloning therefore proves fresh identities and retirement rather
than pretending a monitor body can make that unsupported transfer.

### Save compatibility and rollback

Scheduling bookkeeping is versioned alongside existing presentation state.
You can upgrade a copy of a 0.1.25 save. For earlier versions, start a new save.
Configuration changes also invalidate grouping policy. Ordinary `on_load` does
not reconstruct work, create objects, change storage or execute guest source.
Valid fronts, models, selections, partial participation, admitted frames, paid
progress and same-tick credits stay retained. Unsupported bookkeeping versions
or index representations are refused rather than reset as empty work.

The following procedure applies only to historical builds.

`tools/monitor_upgrade.py --baseline-version 0.1.16` verifies the immutable release
hash and a real old/new mod-version transition. It uses matching 2.1.23 data in both
content modes, followed by an ordinary cold process. While this branch keeps
its release version, explicitly pass `--test-version 0.1.17`. Only a private copy's
version/name metadata and matching package manifest change. Production payloads
are compared byte-for-byte. No source version or published archive is mutated.
The default historical 0.1.4 path still uses 2.0.77 to create the old save and
2.1.23 for upgrade. That history is not new-client acceptance.

Back up the save and old archive before upgrading. Rollback restores that
pre-upgrade save together with its matching old mod and engine/content mode.
An in-place downgrade of a newly saved scheduling representation is not promised.
