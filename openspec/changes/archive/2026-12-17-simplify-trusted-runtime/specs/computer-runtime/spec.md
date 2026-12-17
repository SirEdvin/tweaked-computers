# Spec Delta

## ADDED Requirements

### Requirement: Fair starts and independent invocation allowance
The scheduler SHALL admit by ready demand, not the number of running computers, distinct ledger identities or compiler cache size. Preparation spends shared credits under existing deferral rules. Each started invocation SHALL have the full configured host allowance less the maintenance reservation for its API work. Its actual accepted charges SHALL also count against the shared total. Once depleted, the scheduler SHALL defer further starts until a later tick.

#### Scenario: An idle population wakes together
- **WHEN** more than 64 otherwise valid computers activate, sleep, then become ready together
- **THEN** idle runs do not consume dispatch opportunities and every persistently ready computer with fitting work gets a turn under finite returning workloads
- **AND** cache eviction, Console traffic and ledger growth do not block an activation by population or change the order across reload.

#### Scenario: A neighbor leaves only enough for preparation
- **WHEN** an invocation completes preparation with less shared headroom than its first API operation needs, but its own full allowance fits that operation
- **THEN** the operation succeeds despite that pressure, including when preparation used the last shared unit
- **AND** any overrun remains charged, maintenance retains its reservation, and no further guest invocation starts against that exhausted tick, even after reload.

#### Scenario: A callback exceeds its own allowance
- **WHEN** either execution mode requests more host work than remains in its individual allowance
- **THEN** the first refused unit has no effect, fatal `E_BUDGET` escapes guest protection, and prior effects survive without retry
- **AND** the saved run faults or the Console command fails under the respective cleanup contract. Pure Lua has no execution meter.

### Requirement: Durable event loss reporting
The recipient SHALL count each new delivery lost to backlog capacity once, by event type and reason, on the physical computer. Counters SHALL survive log eviction, replacement and supported reloads. A throttled Console warning SHALL summarize losses outside the event queue. A refused warning SHALL NOT suppress counters or cause recursive loss. Rejection SHALL NOT revoke valid outputs, stop the run, or evict prior deliveries.

#### Scenario: Excess deliveries arrive before and after reload
- **WHEN** a full inbox rejects repeated deliveries while output is also under pressure
- **THEN** earlier FIFO entries remain intact, entry and byte refusals are distinguishable, and a later warning summarizes unapplied warning counts without a message per loss
- **AND** admission deferral, cancellation, invalid input and successful coalescing do not count as losses.

#### Scenario: Due timer has nowhere to go
- **WHEN** a due timer cannot merge with an existing delivery or enqueue a new one
- **THEN** count the lost delivery, retire a one-shot or advance a recurring deadline on its original schedule, and continue with other due timers
- **AND** a later free slot does not replay the lost event. An already queued recurring timer still coalesces missed intervals.

#### Scenario: A pending resize cannot grow
- **WHEN** replacing an accepted resize would exceed capacity
- **THEN** preserve the original event, order and charges for retained data, count only the rejected update and keep the run active.

### Requirement: Aggregate Data and exclusive ownership
Generic Data SHALL use aggregate byte and depth checks, including positive charges for keys, containers and entries. It SHALL retain finite values, dense arrays or string maps, cycle rejection and mutation isolation. The host SHALL reject guest metatables, functions and handles at plain-data boundaries without invoking guest behavior, even for nested values. No fallback path SHALL restore retired per-string, node, key-count, key-length or table-width caps.

#### Scenario: Wide input and large strings
- **WHEN** valid Data within budget contains more than 1,024 entries, a string beyond 16,384 bytes or a state key beyond 64 bytes
- **THEN** set, get, delete, supported reload and applicable complete service transfers succeed without truncation
- **AND** more than 256 state keys and more than 4,096 nodes are accepted whenever their complete accounted representation fits.

#### Scenario: Replacement cannot fit
- **WHEN** a replacement exceeds final aggregate capacity, violates depth or contains a nested object with custom traversal
- **THEN** the operation refuses before mutation, preserves prior data and counters, and executes no guest traversal, indexing or conversion hooks.

#### Scenario: Synchronous input and detached output
- **WHEN** the caller changes an input after storage or changes the mutable result of a later read
- **THEN** neither change reaches stored state or a different consumer, including through nested aliases
- **AND** service-specific schemas, physical authority, complete-result rules and the native circuit exception still apply.

### Requirement: Guest metatable isolation
Both execution modes SHALL support `getmetatable` and `setmetatable` for temporary guest tables. Guest metamethods SHALL use the same execution context and authority. The host SHALL exclude weak tables, finalizers and access to host or primitive metatables. Guest raw operations SHALL NOT grant access to host backing tables or enable later modification of installed metadata to introduce excluded behavior.

#### Scenario: A temporary vector object
- **WHEN** a player defines an `__index` method table and an `__add` function and uses colon syntax inside one invocation
- **THEN** guest lookup, arithmetic, implicit self and raw access work, but the object cannot enter explicit state or committed Console storage.

#### Scenario: Protected identity and re-entry
- **WHEN** guest code tries to change a facade, use a protected table as a metatable, introduce `__gc` or `__mode` through an alias, or obtain the string metatable
- **THEN** no forbidden behavior, host reference or changed shared state becomes available
- **AND** errors, nested guest calls and replacements in pattern helpers cannot bypass stop, ownership or fatal admission.

## MODIFIED Requirements

### Requirement: Native named-handler execution
The saved-program runtime SHALL execute one active declaration document using named, non-suspending native Lua handlers conforming to the `program-source` contract and `api/computer.d.lua`. It MUST NOT interpret Lua instructions, introduce a VM fallback, expose a filesystem, or emulate an operating-system shell. The independent Console SHALL obey the trusted `console-shell` contract; it does not relax saved-handler syntax, create background callbacks or replace the saved program.

#### Scenario: Start an event-driven program
- **WHEN** the player runs a valid document defining an exported `start` function
- **THEN** the computer starts a new generation and queues that handler once for eligible dispatch outside recovery
- **AND** subsequent callbacks run only for registered events, subscriptions or timers.

#### Scenario: Reject unsupported execution features
- **WHEN** a document requests an unsupported language feature, dynamic code loading, coroutine suspension or forbidden host access
- **THEN** validation reports a source-located diagnostic before activation
- **AND** the previous valid active program is not replaced.

#### Scenario: Validate and reconstruct the same language
- **WHEN** a saved candidate is validated for activation or an accepted active source is reconstructed for dispatch
- **THEN** both operations enforce the same function and literal configuration grammar and named-handler rules
- **AND** neither stored metadata nor caller-supplied generated text bypasses source validation or selects another execution path.

### Requirement: Simulation timers and bounded queues
Timers SHALL use simulation ticks, persist deadlines and address named handlers. One-shot timers SHALL fire at most once; recurring timers SHALL not replay unbounded missed intervals. Event backlog SHALL remain bounded with nonfatal rejection of incoming excess deliveries. Native circuit snapshot size SHALL not consume generic guest-payload byte/node capacity; circuit notifications SHALL still consume queue entries and bounded envelope accounting.

#### Scenario: Paused game and closed save
- **WHEN** simulation ticks do not advance
- **THEN** timer deadlines do not advance through wall-clock time.

#### Scenario: Overdue timer after a power interruption
- **WHEN** a pre-cutover save is offered or a supported recurring timer is overdue
- **THEN** pre-cutover data stays inert and recoverable without an inline upgrade
- **AND** ordinary canonical recurring timers still admit at most one overdue event with missed-interval count aligned to the original interval.

#### Scenario: Large observation fits an otherwise available queue
- **WHEN** a trusted circuit notification has more native signal data than generic Data/peripheral payload ceilings allow, but a queue entry and its envelope fit
- **THEN** its complete observation is retained and delivered without a size-induced fault or truncated arrays.

#### Scenario: Slow consumer still reaches backlog protection
- **WHEN** pending notifications exhaust the existing queue entry or envelope allowance
- **THEN** refuse the incoming delivery and report the loss without stopping the run or clearing its output
- **AND** do not retry it, suspend the run or overwrite earlier work.

#### Scenario: Cold delivery preserves the accepted observation
- **WHEN** a save contains accepted subscriptions and large undispatched circuit events
- **THEN** cold load retains their observation data, ordering and run identity without startup or output replay
- **AND** subsequent dispatch does not reintroduce a generic payload ceiling or use retained observations to answer fresh reads.

### Requirement: Program print uses the computer Console
`print(...)` SHALL append one entry to the current computer's bounded Console, converting arguments with the existing safe `tostring`, joining them with tabs, and returning no values. Zero arguments SHALL append an empty entry. `computer.log(text)` SHALL retain its string-only input, exact program argument count, and zero-result contract. Both routes SHALL use bounded local-output and host-work admission. Program printing SHALL NOT emit Factorio chat, host stdout or host log output. In a saved-program callback, admitted entries SHALL be published in call order when the callback ends; Console commands SHALL publish immediately.

#### Scenario: Print false and nil in position
- **WHEN** a saved callback evaluates `print("value", false, nil, 3, nil)`
- **THEN** one raw Console entry contains `value\tfalse\tnil\t3\tnil`, with no added trailing newline
- **AND** the displayed snapshot follows the existing tab-to-space presentation rule without altering stored bytes.

#### Scenario: Preserve print return arity and empty output
- **WHEN** a saved callback evaluates `select("#", print())`
- **THEN** the result is zero and exactly one empty print entry is appended
- **AND** no fabricated nil result or duplicate entry is produced.

#### Scenario: Keep reference descriptions safe
- **WHEN** a callback prints a plain table, guest function or authentic API facade
- **THEN** the corresponding existing safe `tostring` description is emitted
- **AND** no host address, internal field traversal or recursive serialization occurs.

#### Scenario: Admit a complete entry before publishing
- **WHEN** conversion, host-work admission or the complete entry byte bound refuses a print invocation
- **THEN** that invocation publishes no partial print entry and performs no print-driven eviction
- **AND** ordinary diagnostics and already completed earlier output retain their existing behavior.

#### Scenario: Existing retention and failure semantics apply
- **WHEN** a callback successfully prints and subsequently faults, or later output fills the rolling Console
- **THEN** the successful entry is not rolled back and is subject only to the existing retention policy
- **AND** Follow-off keeps output live without automatic scrolling, under the Console's accepted changed-text selection-reset and existing eviction rules.

#### Scenario: Empty entries remain bounded
- **WHEN** a program repeatedly appends empty entries
- **THEN** every empty entry consumes metadata bytes even without text
- **AND** entries with text consume both text and metadata within the same byte allowance.

#### Scenario: One append evicts several old entries
- **WHEN** a fully admitted entry requires removal of an old prefix to satisfy the aggregate byte allowance
- **THEN** only the necessary oldest entries are discarded, and all surviving entries retain their text, ticks, and order
- **AND** the truncation indicator and saved array representation retain their existing meaning.

#### Scenario: Refused append preserves retained history
- **WHEN** formatting, complete entry size, or host-work admission refuses an entry while the log is full
- **THEN** that append changes no retained entry, byte count, or truncation flag
- **AND** a separate host fault diagnostic can still follow the existing diagnostic-retention policy.

#### Scenario: Callback output is published once
- **WHEN** a saved-program callback calls `print` and `computer.log` several times and then returns
- **THEN** the Console receives all admitted entries after the callback, in call order, with the callback tick
- **AND** the retained entries, byte count and truncation flag equal the result of appending each entry immediately.

#### Scenario: Buffered output precedes a fault
- **WHEN** a saved-program callback prints and then fails, stops or is refused by host admission
- **THEN** its admitted entries are published before any fault or diagnostic entry
- **AND** the refused entry is not published.

#### Scenario: Two charges per print
- **WHEN** a saved-program callback calls `print`
- **THEN** argument work is admitted before any native conversion, and one further charge admits the bytes and the entry
- **AND** a refused print publishes nothing, and Console eviction work is charged once per callback.

#### Scenario: Console commands are unchanged
- **WHEN** a player runs a Console command that prints
- **THEN** its entries, charges and publication time follow the existing immediate rules.

### Requirement: Deterministic revised resource accounting
The runtime SHALL permit revised internal charges and quota-failure positions under the shared start threshold and hard individual allowance. The same runtime version, input, settings, and remaining credits SHALL produce equal admission outcomes with warm or cold host caches. Completed effects and spent credits SHALL remain authoritative. Clock measurements and process-local cache history MUST NOT determine admission.

#### Scenario: Costs differ from an earlier version
- **WHEN** the revised runtime executes a program close to a resource ceiling
- **THEN** its charged amount and first E_BUDGET location can differ from an earlier version
- **AND** successful effects remain in execution order, a refused effect does not occur, and already completed effects are not rolled back or replayed.

#### Scenario: Optimized accounting preserves warm and cold refusal
- **WHEN** identical input starts with identical remaining credits under warm and cold helper or compiler caches
- **THEN** both executions accept the same operations, retain the same paid prefix, and refuse at the same new accounting boundary
- **AND** cache warmth grants neither free work nor additional authority.

#### Scenario: Shared pressure survives settings changes and reload
- **WHEN** program, Console, and maintenance work have consumed credits and a live setting changes or the save is cold-loaded
- **THEN** admission uses the current ceilings and authoritative spent counters without renewal or refunds
- **AND** a lowered allowance refuses new work when the remaining allowance is insufficient.

#### Scenario: Combined reservations cannot cross a completed effect
- **WHEN** several private reservations are combined into one bounded admission unit
- **THEN** refusal occurs before that unit's effects, and successful earlier units remain committed
- **AND** no operation executes on credit that a later check can refuse.

### Requirement: Approved native helper surface
Both modes SHALL expose the documented native Lua helpers, including patterns, deterministic math and guest-table metatables. They SHALL preserve safe formatting, guest/host separation and protected objects. No dynamic code loading, host reflection, shared random state or GC control SHALL become accessible.

#### Scenario: Same helpers in both execution modes
- **WHEN** either mode uses the existing approved helpers
- **THEN** `_VERSION` remains `Lua 5.2` and `unpack == table.unpack` remains true
- **AND** native numeric results and native library errors replace temporary-value instrumentation, without widening device numeric domains.

#### Scenario: No new host surface
- **WHEN** source requests `game`, `storage`, `debug`, `_G`, `_ENV`, dynamic loading, host metatables, or an unapproved library member
- **THEN** the existing exclusion remains effective before any unauthorized effect.

#### Scenario: Protected libraries remain immutable
- **WHEN** an invocation uses indexing, raw helpers, table helpers, or a captured callable to change an API namespace or facade
- **THEN** the protected operation is refused
- **AND** another invocation cannot observe a modified shared helper or hidden backing table.

#### Scenario: String indexing cannot expose hidden host members
- **WHEN** an invocation indexes a string through a literal, an alias, or a computed member name
- **THEN** only approved string members can be obtained
- **AND** match, gmatch, gsub and pattern find work through the same guest surface, but dump and private host helpers remain hidden.

#### Scenario: Guest and host helper scopes remain isolated
- **WHEN** a native comparator or protected error handler enters guest code, or a checked service enters host code
- **THEN** each side receives only its intended string-member scope
- **AND** success, ordinary failure, fatal host refusal, and stop restore the preceding scope without changing later host handlers.

### Requirement: Host-only resource admission
Source validation, reconstruction, API work, and background maintenance SHALL retain deterministic admission. Shared host work and its maintenance reservation SHALL not meter ordinary Lua operations. Warm/cold caches, settings changes, reset actions, and save/load SHALL not renew retained host credits.

#### Scenario: Settings and effective limits
- **WHEN** a player reads common limits or mod settings in the new format
- **THEN** callback_work, callback_allocations, callback_depth, tuple_entries, and generated_source_bytes are absent from common limits
- **AND** tc-callback-work and tc-callback-allocations are absent from settings
- **AND** effective limits expose aggregate capacities and the shared start threshold, not retired shape or population ceilings.

#### Scenario: Boundary-only string and table limits
- **WHEN** a player reads the effective Data and transport limits
- **THEN** `string_bytes` and `table_entries` are absent; aggregate bytes and traversal depth constrain transfers, not temporary values
- **AND** API-specific and native-circuit exceptions remain unchanged.

#### Scenario: A native loop does not spend host credits
- **WHEN** a finite computation makes no host API call after reconstruction
- **THEN** its Lua operations do not consume host-work credits
- **AND** actual source, API, UI, and maintenance work still consumes its retained allowance.

#### Scenario: Returning invocations retain fair selection
- **WHEN** finite program callbacks and Console commands compete
- **THEN** the existing ready rotation, one item per computer per tick, and program/Console alternation remain effective
- **AND** no estimated full guest-execution reservation delays a neighbor merely because a removed quota once existed.

### Requirement: Removal of superseded execution machinery
The replacement SHALL delete execution-only instrumentation, accounting, wrappers, settings, and obsolete test machinery after their required boundary responsibilities are transferred. No inactive guarded backend, no-op guard compatibility layer, or alternative execution selector SHALL remain. Surviving source, authority, persistence, output, and host-work protections SHALL retain executable tests.

#### Scenario: Production cleanup audit
- **WHEN** the trusted runtime implementation is reviewed and packaged
- **THEN** the instrumenting emitter, operation probes, temporary ownership/depth/tuple meters, staged assignment/sort, and guest-result allocation reservations are absent
- **AND** imports, generated export discovery, settings, and active limit descriptions use the replacement rather than a retained sandbox module.

#### Scenario: Retire guarantees without deleting surviving coverage
- **WHEN** a fixture previously asserted execution-budget termination or temporary-value refusal
- **THEN** it is replaced by finite native-behavior assertions or removed with an explicit supersession record
- **AND** its independent authority, host-admission, persistence, output, and source-validation assertions remain tested.

#### Scenario: Preserve historical evidence
- **WHEN** cleanup removes current runtime machinery and generated documentation inputs
- **THEN** historical change artifacts, immutable test evidence, and unrelated implementation work remain unchanged
- **AND** unsupported storage is rejected without migration or fallback.

### Requirement: Run-scoped source validation reuse
A saved-program callback SHALL NOT validate its source again when its run still holds reusable scaffolding for the same exact active source. The reused result SHALL give the same handlers, effects, charges and refusals as a new validation. A callback SHALL execute only program text from a source that the current process validated. The number of distinct running programs and Console activity SHALL NOT cause repeated validation.

#### Scenario: Later callback with reused scaffolding
- **WHEN** a run that paid compilation receives a later callback and its scaffolding for the same exact source is reusable
- **THEN** the host does not validate the source again
- **AND** the callback has the same declared handlers, effects, charges and refusals as a callback that validates the source

#### Scenario: Peer without the process cache
- **WHEN** a peer has no scaffolding for a paid run after a late join or a reload
- **THEN** that peer validates the exact active source one time without a compilation charge
- **AND** its effects, charges and refusals equal those of a peer that reused scaffolding

#### Scenario: Many distinct running programs
- **WHEN** more distinct active sources than fit in the independent compiler cache receive callbacks
- **THEN** each run validates its source at most one time in a process after its first callback
- **AND** validation of other sources or Console commands between the callbacks causes no new validation for a running program

#### Scenario: New run or changed source
- **WHEN** a computer starts a new run, activates a changed source or has no reusable scaffolding
- **THEN** the host validates that exact source before it executes program text
- **AND** it never executes text that a caller or saved data supplied as already validated

## REMOVED Requirements

### Requirement: Inert legacy power-restoration registration
**Reason**: There is no electrical restoration event on a power-free computer or old queue import.
**Migration**: Remove `power_restored` registrations and historical event handling before manual import. Registration now fails as an unknown event.
