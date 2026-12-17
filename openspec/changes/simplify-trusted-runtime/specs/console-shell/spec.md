# Spec Delta

## ADDED Requirements

### Requirement: Charge retained Console data by size
The shell SHALL charge each distinct retained table once, each edge and binding even for aliases, and positive metadata for records, pending commands and output. It SHALL NOT impose independent node, binding, pending-entry or output-entry ceilings. Recovery Mode SHALL preserve authorized pending work without executing or accepting commands.

#### Scenario: Aliases and cycles
- **WHEN** a valid cyclic graph with many references fits the byte and depth limits
- **THEN** the shell retains identity across reload without charging repeated copies of the same table
- **AND** additional empty bindings eventually exhaust capacity without partial publication.

#### Scenario: Submission is unavailable
- **WHEN** a player submits in recovery or the next record cannot fit pending bytes
- **THEN** the refusal is visible, the draft remains editable and accepted work is not displaced.

## MODIFIED Requirements

### Requirement: Visible ordered results and diagnostics
Submitted commands, printed output, expression return values, and shell errors SHALL appear in the bounded selectable Console in execution order and be distinguishable from program diagnostics. Print and log output SHALL use the admitted command owner and preserve the same bounded retention contract as program output.

#### Scenario: Console values and live Follow behavior
- **WHEN** commands and output are displayed or Follow changes
- **THEN** `print(...)` SHALL preserve nil/false positions and return no values. Zero-result expressions SHALL not display a fabricated nil. Follow-off SHALL keep the single Console text box live without automatic scrolling, preserving the reader's viewport rather than freezing output. Incoming changed text MAY clear native selection; native selection/copy SHALL work between updates and unchanged text SHALL NOT be reassigned. Follow-on SHALL resume tailing, without a separate snapshot view, per-entry widgets or Refresh action. Aggregate output bytes and visible truncation SHALL apply; discarded bytes SHALL NOT be recovered or unrelated bytes reselected.

#### Scenario: Print a tuple without duplicate output
- **WHEN** `print(false, nil, 3)` executes
- **THEN** one print entry displays those three values in order
- **AND** no extra expression-result entry is emitted for the print call.

#### Scenario: Display values and recover from syntax failure
- **WHEN** a player submits `false`, `nil`, an invalid line, and then `2 + 3`
- **THEN** the Console distinguishes false, one nil result, a source-located shell error, and the numeric result of the final expression
- **AND** syntax failure does not prevent later commands.

#### Scenario: Local output retains command attribution
- **WHEN** a command calls print and computer.log through the private local-output route
- **THEN** each successful call appends exactly one entry with its existing shell attribution and no return values
- **AND** all attribution bytes count toward the existing output bound before publication or eviction.

#### Scenario: Refused output cannot evict earlier entries
- **WHEN** a command's next entry exceeds a byte bound or lacks host-work credit
- **THEN** that entry causes no partial append, history eviction, or truncation-flag change
- **AND** earlier successful output remains committed, subject to ordinary retention by later output or host diagnostics.

#### Scenario: Log argument compatibility is unchanged
- **WHEN** computer.log receives extra arguments in a command or saved callback
- **THEN** the Console override retains its documented ignored-extra-argument exception
- **AND** the saved callback retains exact one-argument validation; both routes still require string text.

### Requirement: Durable shell values without saved executable objects
Successful commands SHALL retain bounded scalar values, table graphs with scalar keys, and authentic peripheral bindings or captured peripheral methods as save-safe values. Aliases and cycles within supported table graphs SHALL survive. Persisting tables with guest metatables, user-defined functions, reference-valued table keys, host objects, or mutable library namespaces SHALL fail without publishing an invalid environment.

#### Scenario: Reuse a peripheral after cold reload
- **WHEN** a successful `p = peripheral.wrap(name, "red")` is saved and loaded in a new process
- **THEN** `p` still identifies the same name, generation, and wire
- **AND** using it performs a new live authority check without replaying the original command.

#### Scenario: Preserve table identity
- **WHEN** `a = {}; b = a; a.self = a` succeeds, the game reloads, and `b.value = 9` succeeds
- **THEN** `a.value` is 9 and `a.self == a` remains true.

#### Scenario: Reject unsupported retained functions
- **WHEN** a command attempts to retain a user-defined function in a shell global or reachable table
- **THEN** the shell reports the unsupported retained value and keeps the previous committed environment
- **AND** it never stores a native function in the save or substitutes command replay.

### Requirement: Trusted native command language
The shell SHALL accept Lua statements, expressions and shell-global assignments using the trusted native language and approved globals/libraries shared with saved programs, including `print`. Locals SHALL be scoped to one submission. Host globals, dynamic loading, coroutines and overwriting reserved API names SHALL remain forbidden. Console syntax SHALL be independent of the declaration saved-program grammar and SHALL NOT relax it.

#### Scenario: Globals survive and locals do not
- **WHEN** `x = 5; local y = 6` succeeds and the next line is `print(x, y)`
- **THEN** output represents `5` and `nil`.

#### Scenario: Preserve the saved-program trust boundary
- **WHEN** a shell command accesses `_G`, `_ENV`, `game`, or attempts to replace `peripheral`
- **THEN** it fails with a shell diagnostic and no host access is granted
- **AND** existing saved-program validation still rejects shell-only syntax.

#### Scenario: Use expanded base globals interactively
- **WHEN** a Console command uses `xpcall`, `rawequal`, `rawget`, `rawset`, `rawlen`, `unpack` or `_VERSION`
- **THEN** it follows the same base-global contract as saved programs
- **AND** successful print calls and displayed expression results keep their existing command attribution, ordering and no-duplicate-output rules.

#### Scenario: Expanded built-ins cannot be replaced
- **WHEN** a command assigns to any added built-in global, including `_VERSION`, rather than a genuine lexical local
- **THEN** compilation rejects the write before execution
- **AND** ordinary local/parameter shadowing remains allowed without modifying the built-in.

#### Scenario: Console values remain ordinary Lua values
- **WHEN** a Console command evaluates a table expression, assigns a scratch table, or calls an ephemeral local function within the same submission
- **THEN** the existing expression/statement, temporary-table and native-call behavior remains available
- **AND** the retention validator still rejects executable values in the committed shell graph.

### Requirement: Bounded command boundaries and deterministic ordering
Console submissions SHALL retain source and compilation checks, aggregate pending, scratch and output byte limits, session isolation and fair non-reentrant scheduling. Pure Lua SHALL be unmetered. Each started command SHALL have the same individual host allowance as a program callback. No started command SHALL be retried.

#### Scenario: Flood the prompt with finite commands
- **WHEN** players submit more finite commands than the pending queue accepts
- **THEN** existing queue limits refuse additional work without discarding accepted entries or drafts
- **AND** returning commands retain program/Console alternation and neighbor selection.

#### Scenario: Preserve accepted order across a save
- **WHEN** two admitted submissions are pending at a save boundary
- **THEN** each executes at most once in its admitted order after reload, with authority rechecked on every preparation attempt
- **AND** commands invalidated by reset, closed authorization, or removal are canceled visibly rather than executed later with stale authority.

#### Scenario: Native temporary work is distinct from retention
- **WHEN** a finite command creates an oversized temporary value and removes it before successful publication
- **THEN** the former temporary-value ceiling does not reject that computation
- **AND** the final scratch graph must fit aggregate bytes, traversal depth and save-safe value rules.

#### Scenario: Oversized final graph
- **WHEN** a command leaves a value that cannot fit the retained graph
- **THEN** publication fails without changing the previously committed graph
- **AND** earlier completed output and external effects remain, with normal shell-owned cleanup.

#### Scenario: Credits are not renewed by shell lifecycle
- **WHEN** a player closes, reopens, or resets Console after host work has been spent in the same tick
- **THEN** the retained host allowance remains spent, including across cold load
- **AND** scratch reset neither faults the saved program nor permits stale pending commands.
