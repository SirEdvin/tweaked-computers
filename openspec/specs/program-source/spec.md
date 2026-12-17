# program-source Specification

## Purpose

Accept saved computer programs as exported function declarations with optional private local helpers, preserving bounded native execution, ordinary calls and explicit persistent state.

## Requirements

### Requirement: Declaration-form saved programs
The system SHALL accept one or more exported `function name(...) ... end` declarations with optional private `local function` helpers, top-level local literal configuration, comments and empty statements. Only exported declarations SHALL supply named handlers. Top-level names SHALL be unique and obey binding restrictions.

#### Scenario: Run a document without a wrapper
- **WHEN** the player validates, saves and runs a document with exported `start` and `sample` functions
- **THEN** validation succeeds without executing either function
- **AND** activation invokes `start` once and makes both exported names available to the existing named-registration APIs.

#### Scenario: A program has no start function
- **WHEN** a valid document exports another function but not `start`
- **THEN** activation succeeds without choosing or executing an arbitrary function.

#### Scenario: Reject duplicate or reserved declarations
- **WHEN** top-level declarations repeat an identifier, use a protected API/library or forbidden global name, or use a reserved binding
- **THEN** validation rejects the document with an original-source diagnostic.

#### Scenario: Reject a document without any exported function
- **WHEN** a document is empty, contains only comments or empty statements, or defines only private local helpers
- **THEN** validation reports that an exported function is required
- **AND** no active run is created or replaced.

### Requirement: Ordinary calls to exported functions
Exported functions SHALL be ordinary ephemeral callable values within their own program. Calls SHALL execute synchronously with supplied arguments, preserve native Lua return adjustment and nil arity, and share the current invocation, host-work context, authority and run. Direct calls SHALL NOT enqueue work, create another callback context or synthesize an event argument.

#### Scenario: Call before scheduling the same function
- **WHEN** `start` calls `sample()` and then registers `computer.every(60, "sample")`
- **THEN** the first call executes immediately with no arguments
- **AND** the later timer dispatch invokes the same declared function with its normal TimerEvent in a fresh callback environment.

#### Scenario: Forward references and mutual calls
- **WHEN** one exported function references another exported function declared later in the document
- **THEN** it resolves that function regardless of declaration order
- **AND** direct or mutual recursion follows native Lua behavior without mod call-depth or execution ceilings.

#### Scenario: Function values preserve ordinary call behavior
- **WHEN** a callback captures an exported function in a local variable or temporary table and calls it directly or through `pcall`
- **THEN** the value remains callable and has stable identity within that callback
- **AND** false values, nil holes, zero-return results and multiple returns retain their ordinary native Lua meanings.

#### Scenario: Calling start is not a lifecycle operation
- **WHEN** another function explicitly calls `start(...)`
- **THEN** it executes that function body as an ordinary call with the supplied arguments
- **AND** it does not create a run generation or reset host-work credits, although explicit API effects in that body still occur.

### Requirement: Private lexical helpers and protected exports
Top-level `local function` declarations SHALL remain private helpers with normal lexical scope, self-recursion and declaration-order visibility. Lexical parameters and locals SHALL shadow exported names normally. Exported bindings SHALL NOT be reassignable by guest code, and ordinary global assignment SHALL remain forbidden.

#### Scenario: Share a private helper
- **WHEN** a local helper is declared before exported functions that reference it
- **THEN** those functions can call the helper
- **AND** the helper is absent from the registerable handler inventory.

#### Scenario: A later local helper is not implicitly hoisted
- **WHEN** an exported function references a private helper whose lexical declaration follows that function
- **THEN** validation rejects the unresolved name rather than treating it as an exported or host global.

#### Scenario: A parameter shadows an exported name
- **WHEN** a function parameter or local has the same name as an export
- **THEN** references and assignments in that lexical scope use the local binding without changing the exported function.

#### Scenario: Reject replacement of a public binding
- **WHEN** a function attempts to assign to an unshadowed exported name, redefine it from inside a callback, or write another global
- **THEN** validation rejects the write before activation.

### Requirement: Explicit named event registration
Automatic export SHALL only populate the declared handler inventory. Except for the existing `start` activation rule, functions SHALL execute as callbacks only through existing explicit registrations, subscriptions or timers. Those APIs SHALL continue to accept exported names as strings, never function values or private helper names.

#### Scenario: Event-like names do not auto-subscribe
- **WHEN** a document declares `monitor_touch` but never registers it
- **THEN** monitor touches do not invoke that function merely because its name matches an event.

#### Scenario: Register a name rather than a value
- **WHEN** a callback registers `"sample"` for a declared exported function
- **THEN** the registration succeeds under existing API validation
- **AND** supplying the function value, an undeclared name, a local helper name or a nested function name fails with the existing argument diagnostic.


### Requirement: Discoverable authoring without Console coupling
The editor starter, in-game Reference and language documentation SHALL teach the saved declaration grammar including optional local configuration and demonstrate one function used both directly and as a named callback. Saved-program functions SHALL NOT be injected into the live Console or its retained value graph.

#### Scenario: Insert and run the starter
- **WHEN** the player inserts the starter into an empty draft and follows Validate, Save, Run
- **THEN** the source uses plain declarations and works through the same compiler and activation path as edited source
- **AND** insertion itself neither saves nor runs the program.

#### Scenario: Console remains separate
- **WHEN** a saved program exports `sample` and a player evaluates that name in Console without a Console binding
- **THEN** it does not resolve to the program function
- **AND** the existing Console rules for ephemeral local functions and forbidden retained user functions remain unchanged.

### Requirement: Declaration-only document boundary
Saved source SHALL permit local literal declarations but no top-level calls, computed initializers, ordinary assignments, loops, conditionals, dotted or method declarations or returns. Every top-level statement SHALL satisfy this grammar. Each callback SHALL construct fresh ephemeral values and functions; durable application values still require explicit state.

#### Scenario: Refuse initialization effects
- **WHEN** a document places `sample()`, `local count = read()`, a peripheral lookup or a state write at top level
- **THEN** validation rejects the statement before any guest effect or active-run replacement.

#### Scenario: Refuse a document-level return
- **WHEN** a document contains a top-level return, alone or beside a valid exported function
- **THEN** validation reports an invalid top-level statement at the original source location
- **AND** it neither executes the returned expression nor ignores the statement to accept the remaining declarations.

#### Scenario: Keep executable values out of persistent data
- **WHEN** a callback attempts to store an exported function or private helper in computer state or another Data-only API
- **THEN** the existing data validation refuses it without changing the previous stored value.

#### Scenario: Ordinary function-body values remain supported
- **WHEN** an exported function creates a temporary Lua table, returns it to another function, or passes valid plain data to an existing state or peripheral API
- **THEN** ordinary value, alias, return-adjustment and Data-validation rules remain unchanged
- **AND** the declaration-only restriction applies to the document top level, not to valid function-body expressions.

### Requirement: Function-program source lifecycle
Supported function-declaration programs SHALL use the existing validate/save/activate flow and retain exact active source independently of later edits. Reload SHALL execute no player code, replay no startup, and reset no spent same-tick credits. Accepting the declaration grammar SHALL NOT require rewriting source, resetting explicit data or replacing a compatible active run.

#### Scenario: Preserve a supported running save
- **WHEN** the updated runtime loads a supported save containing an active function-declaration program
- **THEN** its run identity, state, timers and admitted work remain compatible without source rewriting or forced restart.

#### Scenario: Resume the original declaration-form snapshot
- **WHEN** a declaration-form program has pending work, a different source is saved but not applied, and the game is cold-reloaded
- **THEN** the next synchronized dispatch reconstructs the original active functions
- **AND** startup and earlier committed effects are not replayed, while retained work and credits remain intact.

#### Scenario: Invalid replacement retains the active run
- **WHEN** a new declaration-form candidate fails validation
- **THEN** the previous valid run, registrations and explicit state are not replaced.

### Requirement: Approved globals in saved functions
Saved function bodies SHALL resolve the expanded globals according to the runtime API companion. Their availability SHALL NOT permit top-level effects, arbitrary global assignment or borrowing saved-program functions from Console. The editor starter and language reference SHALL demonstrate program `print` while retaining documentation for `computer.log`.

#### Scenario: Print from a saved function
- **WHEN** a valid saved callback calls `print("hello", false, nil)`
- **THEN** validation succeeds and dispatched execution emits the existing bounded program output
- **AND** validation and saving alone emit no output.

#### Scenario: Top-level print remains invalid
- **WHEN** a saved document contains a top-level `print("hello")` outside a function
- **THEN** validation rejects its source shape before activation
- **AND** the previous valid active run and its state are not replaced.

#### Scenario: Teach the ordinary printing path
- **WHEN** the player inserts the starter, then validates, saves and runs it
- **THEN** its initial message uses `print` with multiple arguments and appears once in the Console
- **AND** the example still demonstrates immediate and scheduled calls, while `computer.log(text)` remains available with its existing string-only contract.

### Requirement: Reserved names in saved programs
Top-level exports and private helpers SHALL NOT use any exposed built-in name. Inner lexical locals and parameters SHALL retain ordinary shadowing. A pre-existing active declaration source that collides with a newly reserved name SHALL fault safely on synchronized reconstruction with exact source and application state retained, never rewrite or silently rebind names.

#### Scenario: Reject a new declaration collision
- **WHEN** a declaration document defines top-level `function xpcall()`, `function unpack()` or `local function _VERSION()`
- **THEN** validation rejects the reserved name with an original-source diagnostic
- **AND** a failed replacement leaves the existing active run untouched.

#### Scenario: Genuine lexical shadowing remains legal
- **WHEN** a callback parameter or body-local binding is named `print`, `rawset`, `xpcall`, `unpack` or `_VERSION`
- **THEN** references in that lexical scope use the local value without replacing the global built-in.

#### Scenario: An older declaration source collides after update
- **WHEN** the next synchronized dispatch reconstructs a supported current-format active source with a formerly permitted top-level name that is now reserved
- **THEN** it reports the reserved-name diagnostic, faults through normal run cleanup and preserves exact source, explicit state and recovery information
- **AND** loading itself executes no player code or source rewrite; the player can rename the declaration and explicitly Save/Run.

#### Scenario: Noncolliding existing source remains compatible
- **WHEN** a current-format declaration program does not collide with a new built-in
- **THEN** it retains its existing source representation, run identity, explicit state and pending work across reload
- **AND** ordinary reload neither rejects the current format nor replays startup. Pre-cutover saves are never eligible.

### Requirement: Consistent function-only repository content
Maintained examples, fixtures, starters, generators and authoring references SHALL use the current declaration grammar. Historical documents, archived plans and independent generated evidence SHALL retain their original meaning. Unrelated Lua tables and host modules are not saved programs.

#### Scenario: Compile the runnable source corpus
- **WHEN** bundled examples, Reference tutorials, planning examples and behavioral fixture sources are checked through the saved-program compiler
- **THEN** runnable cases compile as declaration programs and retain their functional assertions
- **AND** deliberately invalid cases exercise the documented grammar and safeguards without preserving a second authoring surface.

#### Scenario: Check the whole checkout and generated package
- **WHEN** maintained content and a newly built package are audited after reference generation
- **THEN** saved-program language descriptions, complete examples, comments and relevant names consistently describe the accepted grammar
- **AND** historical evidence is distinguished from current guidance, not rewritten.

#### Scenario: Preserve independent history and evidence
- **WHEN** historical checkout prose or examples are cleaned up
- **THEN** no Git history, published release asset, external frozen receipt or player save is rewritten
- **AND** the updated checkout does not claim that a changed example or workload was executed by an earlier verification run.

### Requirement: Validated native source boundary
Both modes SHALL enforce source bytes, syntax, nesting, protected bindings, compilation work and native limits. Ordinary identifiers, tokens, syntax nodes and exports SHALL have no independent count or length ceilings. Validation SHALL reject forbidden access before execution. Native operations SHALL run without injected checkpoints. Stored executable text cannot override validated source.

#### Scenario: Validate without executing
- **WHEN** a candidate uses valid declaration syntax and side-effecting calls inside functions
- **THEN** validation identifies exports without invoking those calls
- **AND** a failed candidate leaves the active run unchanged.

#### Scenario: Native loading follows validation
- **WHEN** validated source reaches invocation
- **THEN** its operations use native Lua, not an interpreter or a second guarded backend
- **AND** source-derived mode and export checks remain authoritative over retained metadata.

#### Scenario: Source limits are not runtime limits
- **WHEN** source exceeds its byte, nesting, compilation-work or native syntax allowance
- **THEN** validation refuses the source without executing it or raising any source allowance
- **AND** accepted bodies have no separate runtime tuple, table-width, recursion, or allocation ceiling.

#### Scenario: Warm and cold validation agree
- **WHEN** identical source and mode have identical settings and remaining host credits
- **THEN** warm and cold validation give equal results and accepted host-charge prefixes
- **AND** caller changes to returned plans cannot modify a private source proof.

### Requirement: Native source diagnostics
Validation SHALL retain original source coordinates. Uncaught native failures SHALL identify the original source line when available, with run and source-revision attribution. Diagnostics SHALL NOT expose host objects, private controls, or generated-source dumps. A missing native column SHALL be reported as column 1, not an invented exact expression position.

#### Scenario: Error in a directly called function
- **WHEN** a timer callback calls another exported function that raises an uncaught error
- **THEN** the diagnostic identifies the failing original source line rather than a private wrapper line
- **AND** attribution still names the active run and source revision.

#### Scenario: Console expression prefix
- **WHEN** an expression-mode Console command fails validation or native execution
- **THEN** the reported position refers to the submitted command, not a synthetic return prefix
- **AND** a native error without a column uses the documented column-1 fallback.

#### Scenario: Non-string failure values
- **WHEN** an invocation throws nil, a table, a function, or an authentic facade
- **THEN** protected calls retain their documented safe value/identity behavior
- **AND** an uncaught diagnostic uses bounded safe text without exposing addresses or traversing arbitrary values.

### Requirement: Fresh invocation bindings without environment caching
Each saved callback SHALL reconstruct fresh function bindings from its active source. Direct calls inside that callback SHALL share its lexical state. Only explicit supported storage SHALL persist between callbacks. Removing execution instrumentation SHALL NOT introduce cached mutable environments or persisted closures.

#### Scenario: Mutated private helper is not durable
- **WHEN** one callback replaces a private lexical function and another callback later runs
- **THEN** the first callback observes its own replacement
- **AND** the next callback reconstructs the original source binding, including after cold load or late joining.

#### Scenario: No source lifecycle change
- **WHEN** new source is saved without applying it while the active run has pending work
- **THEN** dispatch uses the original active source and run identity
- **AND** validation, loading, and reconstruction do not replay startup or earlier device effects.

### Requirement: Trusted execution guidance
The language guide and in-game Reference SHALL describe the trusted execution policy for both modes. They SHALL preserve runnable declaration examples and explain explicit persistence. They SHALL warn about game stalls and memory exhaustion without claiming unrestricted Lua or direct Factorio access.

#### Scenario: Review the language before running code
- **WHEN** a player reads runtime guidance or Console help
- **THEN** the text distinguishes temporary native values from bounded API and retained data
- **AND** it states that Stop cannot interrupt Lua that never returns control to the host.

### Requirement: Fresh configuration literals
A top-level `local` SHALL accept scalar literals (including nil and negative finite numerals) and nested table literals with implicit array positions, named fields or literal keys. Initializers SHALL NOT read a binding, evaluate an operation other than numeric negation, call code or invoke a metamethod. Bindings SHALL follow lexical order. The host SHALL recreate them per scheduled invocation, not persist them as implicit state.

#### Scenario: Private configuration is not shared across callbacks
- **WHEN** a program declares a local settings table and a helper, then changes a nested field and calls the helper directly
- **THEN** the helper observes the change, but a later scheduled call and a cold reconstruction see the original literal
- **AND** neither configuration nor private helpers appear in the registration list or Console.

#### Scenario: A hidden initializer tries to call a device
- **WHEN** an initializer uses a call inside a nested value or computed key
- **THEN** validation reports its source location without running the call, changing the draft or replacing the active run.

### Requirement: Native body syntax in both modes
Function bodies and Console commands SHALL accept Lua 5.2 labels and legal `goto`, guest method declarations and calls, and ordinary field spelling, including names reserved as bindings. String method syntax SHALL use the same guest helpers as dot calls. Host APIs SHALL retain dot-call signatures and argument validation without implicit receiver adaptation.

#### Scenario: Ordinary fields do not grant authority
- **WHEN** a guest table uses `__tc_status` or `_ENV` as a field name and a guest method reads it
- **THEN** the field acts like its quoted key, without exposing a protected binding or the host environment.

#### Scenario: Native method semantics and errors
- **WHEN** a guest uses `s:sub(1)`, a local method with implicit self or a legal label jump
- **THEN** argument evaluation and return arity match native Lua, including evaluation of a receiver once
- **AND** a jump into the scope of a local is rejected with a source location before activation.

#### Scenario: Dense but fitting programs
- **WHEN** separate legal sources within the applicable byte, depth and work allowances exceed the former 64 exports, 64 identifier bytes, 4,096 tokens or 4,096 syntax nodes
- **THEN** validation, activation, registration by full name and supported reconstruction use the complete source and names without truncation
- **AND** hidden export machinery does not consume guest local slots or select an unvalidated function.
