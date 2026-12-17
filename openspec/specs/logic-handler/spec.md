# logic-handler Specification

## Purpose

Bridge bounded computer programs to ordinary Factorio circuit signals through physically distinct input, computer-network and output sections, with deterministic change notifications and fail-safe outputs.

## Requirements

### Requirement: Three isolated physical roles
A logic handler SHALL occupy a rotatable 3×1 footprint with input, middle computer-network and output sections. Each role SHALL provide clearly identified red/green connection points. Factory signal roles MUST NOT connect internally to the discovery role or relay discovery paths.

#### Scenario: Rotate the handler
- **WHEN** the player rotates a placed handler
- **THEN** all three roles rotate consistently and remain visibly distinguishable without swapping their logical meanings or leaking signals between them.

### Requirement: Quality-aware input inspection
The API SHALL require explicit red or green input selection. Each read SHALL query that native input directly, without a signal cache, mod inventory ceiling, sorting, normalization, reaggregation or validation of engine-produced values. Collections SHALL preserve native order, fields and signal categories, with no ordering guarantee. Missing signals SHALL read as zero; no signals SHALL return an empty array. Returned tables SHALL not expose mutable host state.

#### Scenario: Same item at different qualities
- **WHEN** normal and higher-quality item signals exist together
- **THEN** they remain distinct in reads, filters, output and change notifications.

#### Scenario: Red and green isolation
- **WHEN** both physical input colors are connected and a caller selects red or green
- **THEN** only that color's native signed-32-bit values are returned; selecting both or omitting the selector fails without registration or mutation.

#### Scenario: Unrelated prototype catalogue grows
- **WHEN** installed mods add unrelated prototypes without changing the selected input
- **THEN** reads query the selected input rather than scanning the prototype catalogue to calculate an admission envelope.

#### Scenario: Native records replace canonical records
- **WHEN** native results omit default identity fields or return signals in a different order
- **THEN** reads preserve those records without filling defaults or sorting
- **AND** item, fluid, virtual, recipe, entity and expansion-specific categories returned by the engine are not rejected by a mod-maintained read whitelist.

#### Scenario: Fresh reads exceed former ceilings
- **WHEN** an input carries 65, 150 or more than 1,024 signals and changes between calls
- **THEN** each call returns its complete current native result, including entries beyond former boundaries, not an older subscription or inspector observation
- **AND** signal names accepted by the engine are not rejected for exceeding the mod's identifier length.

### Requirement: Shared combinator-style output
The handler SHALL broadcast one output set identically on red and green. Writes SHALL validate caller data and replace the bank atomically within native domains, without mod signal-count/name ceilings or sorting. Native optional identity fields SHALL be accepted. Own-output reads SHALL query its native configuration, not cached values or network totals. Failed replacement SHALL preserve the previous bank and writer, subject to existing engine-failure recovery.

#### Scenario: Output is visible on either wire color
- **WHEN** an authorized computer successfully replaces the output set
- **THEN** red and green output networks receive the same contribution through Factorio's native circuit update behavior.

#### Scenario: Rejected output remains unchanged
- **WHEN** a write contains duplicate effective identities, an invalid prototype/quality, an out-of-range count or exceeds native capacity
- **THEN** the previous output and writer ownership remain unchanged.

#### Scenario: Native-size replacement and own-output readback
- **WHEN** a valid bank exceeding 64 entries fits the native output section and another emitter shares its output wire
- **THEN** the whole replacement succeeds and readback contains only this handler's contribution, without canonical ordering or injected default fields.

#### Scenario: Native defaults remain valid caller input
- **WHEN** a caller supplies an item identity with omitted type or normal quality, including a record obtained from a native read
- **THEN** validation interprets native defaults without requiring an expanded record
- **AND** identities differing only by explicit versus omitted defaults are duplicates, not independent outputs.

### Requirement: Tick-sampled change subscriptions
Named handlers SHALL subscribe to explicit red/green inputs with optional identity filters. Count limits SHALL apply only at registration. Outside Recovery Mode, accepted subscriptions SHALL observe native inputs each tick without inventory caps or persisted jobs. Only changes or requested initial/resync observations SHALL emit events. Native hints may skip unchanged reads but MUST NOT skip connectivity checks or initial/resync. Comparisons SHALL use effective identities/counts, not order.

#### Scenario: Unchanged input
- **WHEN** consecutive selected input snapshots and connectivity are identical, possibly with different array ordering or omitted versus explicit default fields
- **THEN** no redundant change event is emitted.

#### Scenario: Signal disappears
- **WHEN** a previously nonzero subscribed signal becomes absent
- **THEN** the event includes its previous value and a current value of zero, not merely a list omitting it.

#### Scenario: Input connection changes without values
- **WHEN** an empty input network is disconnected
- **THEN** the subscription distinguishes the connectivity change from a still-connected zero-valued input.

#### Scenario: Admission happens at registration only
- **WHEN** a user exceeds the existing per-computer or aggregate subscription-count allowance
- **THEN** registration fails before adding a subscription or changing existing baselines
- **AND** accepted subscriptions are not re-admitted or retired because of that refusal, signal growth or a distinct sampled-device count.

#### Scenario: Large filters and complete event delivery
- **WHEN** an accepted subscription observes or filters more than 1,024 valid identities and its event queue has backlog capacity
- **THEN** its baseline and delivered previous/current/changes arrays contain all applicable entries, without a filter-count, generic Data or per-event signal-size rejection
- **AND** native records remain unnormalized and unsorted throughout delivery.

#### Scenario: Retained observations are not a read cache
- **WHEN** previous observations or undispatched events exist
- **THEN** they serve comparison and delivery only; a direct read or new registration baseline queries the native input independently
- **AND** callback mutation cannot change another subscriber's event or the next comparison baseline.

#### Scenario: A sample succeeds but the delivery does not fit
- **WHEN** a valid observation changes and the recipient lacks envelope bytes or an entry slot
- **THEN** the baseline advances, the recipient records one loss and other subscribers remain independent
- **AND** the next change compares against the last observation, not the last delivered event. Native signal arrays remain complete and exempt from generic Data charges.

### Requirement: Defined observation and delivery timing
The API SHALL distinguish sample tick from callback-dispatch tick and document native previous-circuit-step observations. It MUST NOT promise same-tick combinational feedback or detection of changes occurring entirely between sampled engine states.

#### Scenario: Controller writes a response
- **WHEN** a callback reacts to a sampled input and writes output
- **THEN** the output becomes observable according to native circuit propagation, not through a fabricated immediate recursive signal event.

### Requirement: Last-writer authority and fail-safe cleanup
The output set SHALL record its last successful writer's computer identity, run generation and access channel. Stop, fault, invalidation or loss of that writer's access SHALL clear its still-owned output. Cleanup MUST run independently of user callbacks.

#### Scenario: A newer writer remains authoritative
- **WHEN** computer A writes, computer B overwrites, and A then stops
- **THEN** B's output remains intact.

#### Scenario: Last writer loses its cable
- **WHEN** the selected same-color path of the current writer becomes invalid
- **THEN** the handler clears the owned output within the published fail-safe reconciliation envelope, even if the writer ignores its detach event.

### Requirement: Durable ownership without replay
Normal save/load SHALL retain valid output values, ownership and subscriptions without replaying writes or granting a new run generation. Blueprint/clone placement SHALL begin with zero output and no writer. Mining/removal SHALL remove subscriptions and invalidate stale handles safely.

#### Scenario: Reload after one completed output write
- **WHEN** the save is loaded outside recovery in a new process
- **THEN** the retained valid output remains the same and no duplicate write event or `start` invocation is required to preserve it.

#### Scenario: Reload with a legacy combined subscription
- **WHEN** a retained signal subscription has both, missing or invalid input selection
- **THEN** the run faults before queued callbacks dispatch, clears its still-owned outputs and discards pending callbacks without silently choosing a wire; the user must update source and restart.

#### Scenario: Resume after maintenance
- **WHEN** Recovery Mode releases a still-owned bank and the save later resumes normally
- **THEN** the host never restores that bank by replay and reconciles each still-authorized subscription against current input
- **AND** changes during suspension do not generate a backlog.

### Requirement: Combinator-style read-only signal panel
The Logic Handler inspector SHALL present one Input signals area and an adjacent Output signals area at normal supported widths. Red and green input entries SHALL appear together in the input area using native-style wire-colored slot backgrounds, grouped by wire with textual identification. The UI SHALL NOT expose expressions, conditions, signal pickers, count editors or output toggles.

#### Scenario: Both input colors carry signals
- **WHEN** red and green input networks both contain signals
- **THEN** both sets are visible together without a wire-selector tab, with red-backed and green-backed slots in the shared input area
- **AND** labels or tooltips identify wire origin without relying only on color.

#### Scenario: Same identity on both wires
- **WHEN** the same signal identity has a value on red and a different value on green
- **THEN** each wire's contribution remains distinguishable in its own colored slot rather than being collapsed into an unlabeled sum
- **AND** the guest API still requires an explicit single input color.

#### Scenario: Small supported window
- **WHEN** resolution or GUI scale requires a narrower layout
- **THEN** the signal regions reflow or scroll without hiding close/copy controls or losing the distinction between inputs and outputs.

### Requirement: Faithful signal identities and counts
Signal slots SHALL display effective native identity and exact signed count, interpreting omitted defaults at presentation without rewriting records. All engine-produced categories SHALL remain inspectable. Disconnected, connected-empty and unavailable inputs SHALL remain distinguishable. Presentation SHALL NOT introduce a sorting or complete-field guarantee for the API.

#### Scenario: Quality and namespace distinctions
- **WHEN** normal and higher-quality items, or an item and recipe with the same name, appear together
- **THEN** they remain separate entries with unambiguous identity details and appropriate native icons where available.

#### Scenario: Negative or large values
- **WHEN** a signal has a negative count or a value near a signed-32-bit boundary
- **THEN** its exact value remains accessible in details/tooltips.

#### Scenario: Empty versus disconnected
- **WHEN** one input is connected with no signals and the other is disconnected
- **THEN** the input region distinguishes those states without fabricated zero entries or treating a failed query as empty.

### Requirement: Own output contribution rather than network totals
The Output signals area SHALL show the handler's own emitted bank, with an explicit label that it is shared across its red and green output wires. It SHALL NOT attribute signals from other emitters on an output network to this handler. Inspection SHALL NOT write a bank, claim ownership or change fail-safe cleanup behavior.

#### Scenario: Another emitter shares the output wire
- **WHEN** an unrelated device emits signals onto a network connected to the handler's output
- **THEN** the inspector shows only this handler's contribution, not the combined output-network totals.

#### Scenario: Writer or handler loses authority or power
- **WHEN** existing fail-safe reconciliation clears the handler's output after authority loss (electrical changes alone no longer clear it)
- **THEN** the next successful inspector update shows the cleared bank without replaying a write or restoring the former owner.

### Requirement: Bounded live signal observation
Signal trays SHALL appear before refresh and query native inputs and own output directly, independently of subscriptions. No native inventory SHALL be rejected or truncated by mod size ceilings. Refresh scheduling and presentation SHALL preserve responsiveness without caching service reads or adding persisted sampling/sorting/validation jobs. Separate-tick observations SHALL remain distinguishable; closing inspection SHALL not affect subscriptions or output ownership.

#### Scenario: Signals change with the inspector open
- **WHEN** inputs change and the inspector refreshes
- **THEN** it displays fresh native observations without reopening or altering subscriptions.

#### Scenario: Query exceeds supported signal capacity
- **WHEN** a native input exceeds 64 or 1,024 signals
- **THEN** every signal remains accessible in the inspector, not a capacity error, hidden tail or apparently complete prefix.

#### Scenario: One input cannot be sampled
- **WHEN** an input is genuinely unavailable while the other input and own output remain available
- **THEN** all trays stay visible, the unavailable input is marked honestly and the other regions continue updating
- **AND** retained presentation state is never returned as a fresh service read or mistaken for an empty successful sample.

### Requirement: Subscription-owned observation membership
Outside Recovery Mode, only inputs with active accepted subscriptions SHALL receive recurring subscription observation. Membership SHALL change with registration, cancellation, run retirement and endpoint invalidation, not by rediscovering subscriptions across all computers every tick. One physical input/color observation SHALL serve its subscribers with independent filters and isolated delivery.

#### Scenario: Many computers without subscriptions
- **WHEN** computers run timers, receive messages or remain idle without signal subscriptions
- **THEN** none receives a signal-work discovery or subscription-sampling visit merely because it exists or is running.

#### Scenario: One-tick native pulse
- **WHEN** an unsuspended active subscription’s input changes for one observable circuit step within the supported envelope
- **THEN** that change is observed at tick-level responsiveness even when its computer is waiting or has queued callbacks; callback dispatch latency remains separately bounded.

#### Scenario: Shared connector and separate colors
- **WHEN** multiple subscriptions use one physical input/color and another subscription uses the other color
- **THEN** the common native observation is shared without merging red/green, selected-wire authority, independent filters or previous observations.

#### Scenario: Last subscriber leaves
- **WHEN** the last subscription for an input/color is canceled or retired
- **THEN** that input leaves recurring subscription work immediately; queued canceled notifications cannot run and no dormant polling remains.

#### Scenario: Initial resync and false-positive change flag
- **WHEN** an initial/resync observation is owed or a native change hint is spuriously true
- **THEN** required observations still occur and actual effective values/connectivity decide ordinary change delivery, not the hint alone.

#### Scenario: Insufficient sample admission
- **WHEN** outside recovery the supported tick observation cannot be completed under current bounds
- **THEN** affected runs follow the existing explicit sampling-failure/fault cleanup rather than silently skipping a pulse, inventing unchanged input or switching to slower polling.

### Requirement: Electricity-independent logic service
Logic Handler reads, subscriptions and outputs SHALL operate without electricity. Factory power changes SHALL neither erase a valid output bank nor manufacture a signal resync. Physical identity, input roles, selected-wire authority and last-writer fail-safe rules SHALL remain enforced.

#### Scenario: No power network
- **WHEN** a valid computer and Logic Handler are wired together outside electrical coverage
- **THEN** reads, subscriptions and native output replacement work normally with isolated input/network/output roles.

#### Scenario: Native factory signal changes during outage
- **WHEN** an external powered producer loses supply while the mod-built handler remains valid
- **THEN** any resulting native signal change is observed normally; the handler itself does not enter a power-paused state.
