# Spec Delta

## MODIFIED Requirements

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
