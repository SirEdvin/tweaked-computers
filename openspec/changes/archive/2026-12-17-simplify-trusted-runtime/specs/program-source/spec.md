# Spec Delta

## ADDED Requirements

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

## MODIFIED Requirements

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
