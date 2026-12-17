---@meta

---This type is a transient guest-owned table or detached snapshot.
---Helpers reject protected namespaces, protected facades and foreign tables.
---Transient reference keys, aliases and cycles are possible.
---Ordinary Data and Console retention have stricter rules.
---@alias TC.GuestTable table<TC.GuestValue, TC.GuestValue>

---Native numeric helpers accept numbers and convertible numeric strings.
---Temporary numeric results can be nonfinite. Data and device domains remain stricter.
---This helper compatibility does not add coercion to computer or peripheral APIs.
---@alias TC.Numeric number|string

---Native string helpers accept strings and numbers where native coercion applies.
---This type does not widen string-only device or persistence arguments.
---@alias TC.StringInput string|number

---This packed transient argument tuple is not a dense Data array when it contains nil.
---@class TC.Tuple
---@field n integer Exact number of positions, including trailing nil.
---@field [integer] TC.GuestValue One-based nonnil value at that position. Holes represent nil.

---This type defines the iterator callback shape.
---For a present entry, the iterator returns key,value.
---At termination, it returns exactly one nil, not zero results.
---This function value cannot persist.
---@alias TC.Iterator fun(t: TC.GuestTable, previous: TC.GuestValue): ...: TC.GuestValue

---This fixed label identifies the guest language family, not unrestricted Lua 5.2 compatibility.
_VERSION = 'Lua 5.2'

---Return the Lua type name. Supply a value, including explicit nil.
---Omission causes a native argument error.
---This helper does not grant native object access.
---Temporary arguments and results have no mod tuple or work ceiling.
---Each native helper determines how it handles extra arguments, rather than service arity.
---@param value TC.GuestValue Required value. Explicit nil has type nil.
---@return 'nil'|'boolean'|'number'|'string'|'table'|'function' name Guest-visible primitive kind.
function type(value) end

---This helper uses stable safe formatting.
---Tables become table, protected handles become API handle, and guest functions
---become guest function. Approved callables become their stable label.
---The helper never uses addresses, recursive inspection or metatable calls.
---Omission formats nil.
---@param value? TC.GuestValue Approved value to describe without exposing internals.
---@return string text Safe description or primitive representation. Output APIs apply their own byte limits.
function tostring(value) end

---Convert a number or numeric string with native conversion.
---Supply a value; omission causes a native argument error.
---An ordinary invalid value returns exactly one nil.
---An explicit base requires a string and an integer base in 2..36.
---An invalid base or type causes a catchable argument failure.
---An omitted or nil base uses ordinary numeric conversion.
---Conversion does not widen API numeric domains.
---@param value TC.GuestValue Number/string to convert. Other ordinary values return nil.
---@param base? integer Optional integer radix 2..36. Nil uses normal conversion.
---@return number|nil number Converted number, or exactly one nil on invalid text/value.
function tonumber(value, base) end

---For a truthy value, this helper returns value followed by the exact supplied
---trailing tuple, including nil holes. For false or nil, it raises the first
---trailing value or the native assertion message.
---This is ordinary failure, not a transaction rollback.
---@param value TC.GuestValue Predicate. Only false and nil fail.
---@param ... TC.GuestValue Trailing results. The helper uses the first value as the failure message when that value is truthy.
---@return TC.GuestValue value Identical successful predicate value.
---@return TC.GuestValue ... Identical trailing positions, possibly zero.
function assert(value, ...) end

---This helper does not return normally. It raises an ordinary guest error,
---including explicit nil or a guest value. It exposes no source-level argument.
---Protected calls can catch the error.
---Earlier state, output and peripheral effects remain committed.
---@param value? TC.GuestValue Error value. Omission has the same effect as nil.
function error(value) end

---Call an approved function with exactly the trailing tuple.
---Success returns true followed by every original result.
---Ordinary failure returns false and exactly one safe error.
---Guest-owned table errors preserve identity.
---The helper makes defensive copies of unowned error records.
---
---Unlike xpcall, pcall cannot return a protected API handle as an error.
---If the function throws such a handle, pcall's own error-snapshot step refuses with E_ARGUMENT.
---Status does not create a mod tuple ceiling.
---Fatal host-work refusal and stop always escape without becoming guest error values.
---@param fn TC.Callable Approved function, not an arbitrary native callable.
---@param ... TC.GuestValue Exact forwarded arguments, preserving nil and aliases.
---@return boolean ok True on normal completion. False on ordinary failure.
---@return TC.GuestValue ... Success results (possibly zero) or exactly one safe failure value.
function pcall(fn, ...) end

---This protected call uses an approved message handler.
---It forwards exact trailing arguments. Success returns true plus exact results.
---Ordinary failure calls handler with one safe error.
---It returns false followed by only the handler's first result.
---If the handler returns no values, the second result is one nil.
---
---Handler re-entry follows native Lua limits, not a mod depth ceiling.
---The wording of an error inside the handler is not stable.
---A fatal failure in fn suppresses the handler.
---A fatal failure in handler suppresses later handlers and effects.
---Neither can suppress private host-work or stop controls.
---Pure Lua execution inside either function has no watchdog.
---
---Guest-owned tables and authentic protected-handle errors preserve identity.
---The helper copies unowned host error records.
---This differs from pcall's handle refusal.
---@param fn TC.Callable Function to call under ordinary-error protection.
---@param handler TC.Callable Error transformer receiving one safe failure value.
---@param ... TC.GuestValue Exact arguments forwarded only to fn.
---@return boolean ok True on completion. False after ordinary failure handling.
---@return TC.GuestValue ... Exact success tuple or exactly one transformed failure value.
function xpcall(fn, handler, ...) end

---Append one Console entry with safe tostring values joined by tabs, without an added newline.
---Zero arguments append an empty entry. This helper returns no values.
---Complete formatting and admission occur before append or eviction.
---Oversized output causes E_LIMIT with no partial entry.
---Earlier output survives later failures.
---
---Saved print and computer.log use the same bounded buffer. Console retains shell attribution.
---Output uses the admitted execution owner, not repeated physical discovery for each entry.
---Entry metadata counts toward console_bytes. Canceled executions cannot append guest output.
---The native display shows tabs as spaces without changing raw retained/copyable bytes.
---@param ... TC.GuestValue Ordered values to format. Nil and false remain in the output.
function print(...) end

---Read a temporary guest table's metatable. Host objects and primitive values are not permitted.
---A copy protects the installed fields. Nested values retain their identity.
---@param t TC.GuestTable Guest table to inspect.
---@return TC.GuestValue result One shallow copy, the protection value for __metatable, or nil if absent.
function getmetatable(t) end

---Install a shallow copy of the supplied fields or remove the metatable with nil.
---The helper refuses protected tables, host objects, weak tables and finalizers.
---Changes to the supplied fields require a new installation. Nested guest values retain identity.
---@param t TC.GuestTable Target guest table. A table with a metatable cannot enter persistent data.
---@param mt TC.GuestTable|nil Guest fields without __gc or __mode, or explicit nil to remove the metatable.
---@return TC.GuestTable result The original target table.
function setmetatable(t, mt) end

---This helper does a raw lookup in a guest-owned table.
---Both arguments are required. An explicit nil or NaN key returns one nil.
---The helper returns the identical stored value without copying or metamethods.
---It refuses protected namespaces, protected facades and foreign tables.
---@param t TC.GuestTable Guest-owned table, not a protected API handle.
---@param key TC.GuestValue Required key position. Explicit nil or NaN means absent.
---@return TC.GuestValue value Exactly one stored value or nil. Aliases remain unchanged.
function rawget(t, key) end

---This helper does a raw guest-table assignment.
---It rejects protected or foreign tables and applies native key rules.
---All three positions are required. Temporary growth has no mod quota.
---A nil value deletes the key. Nil and NaN keys are invalid.
---
---Insertion, replacement, and deletion use native table behavior.
---An invalid key does not change the table.
---@param t TC.GuestTable Mutable guest-owned table.
---@param key TC.GuestValue Valid nonnil, non-NaN guest key, including transient references.
---@param value TC.GuestValue Required value position. Nil deletes the key.
---@return TC.GuestTable table Identical input table, not a defensive copy.
function rawset(t, key, value) end

---This helper requires one argument.
---It returns byte length for strings or the native border for guest tables,
---not map cardinality. It refuses protected API tables and foreign values.
---@param value string|TC.GuestTable Byte string or guest-owned table.
---@return integer length Nonnegative byte length or native sequence border.
function rawlen(value) end

---This helper requires both positions, including explicit nil.
---It compares approved guest values with raw identity/equality, without copies or metamethods.
---It can compare authentic facades and functions without exposing their protected fields.
---@param a TC.GuestValue First approved value.
---@param b TC.GuestValue Second approved value.
---@return boolean equal Whether native raw equality holds.
function rawequal(a, b) end

---Return the trailing tuple width for '#', or its suffix at a nonzero integer index.
---A positive index beyond the end returns zero values.
---Negative indexes count from the end. Native index limits apply.
---No mod tuple ceiling applies.
---Zero and too-negative indexes cause failure.
---The helper never collapses nil positions.
---@param index integer|'#' Required selector. An integer must be within the tuple domain.
---@param ... TC.GuestValue Ordered input tuple, possibly empty.
---@return TC.GuestValue ... Suffix positions or one integer width for '#'.
---@overload fun(index: '#', ...: TC.GuestValue): count: integer # The index '#' selects count, the exact number of trailing positions, including nil. This overload returns one integer.
function select(index, ...) end

---Advance native guest-table iteration. The helper does not guarantee order.
---The first call uses an omitted or nil key.
---A present entry returns key,value. Completion returns exactly one nil.
---An invalid previous key or access to a protected or foreign table causes ordinary failure.
---@param t TC.GuestTable Guest-owned table/snapshot to iterate.
---@param key? TC.GuestValue Previously returned key. Omission or nil starts iteration.
---@return TC.GuestValue key Next nonnil key on a present entry.
---@return TC.GuestValue value Identical value at that entry.
---@overload fun(t: TC.GuestTable, key?: TC.GuestValue): absent: nil # Iteration completion returns exactly one nil (absent), with no value position.
function next(t, key) end

---Return exactly iterator,table,nil for raw iteration without a guest __pairs hook.
---Values retain identity. This helper grants no access to protected or private host tables.
---It does not guarantee sorting.
---@param t TC.GuestTable Guest-owned table/snapshot.
---@return TC.Iterator iterator The same approved next helper.
---@return TC.GuestTable state Identical table.
---@return nil initial Explicit initial control value. This position is present.
function pairs(t) end

---Return exactly iterator,table,0 for raw iteration without a guest __ipairs hook.
---The iterator advances integer indexes from one until the first absent slot.
---False is present. The iterator returns index,value for a present slot.
---At termination, it returns exactly one nil.
---Native Logic arrays retain their domain.
---@param t TC.GuestTable Guest-owned table/snapshot.
---@return TC.Iterator iterator Approved native sequence iterator.
---@return TC.GuestTable state Identical table.
---@return integer initial Always zero. This is an explicit third result.
function ipairs(t) end

---These helpers reject protected facades, protected namespaces, and foreign tables.
---Native sequence borders determine ranges, including for sparse tables.
---Temporary movement, growth, and comparisons have no mod work or allocation quota.
---@class TC.TableLibrary
table = {}

---Pack exact argument arity in n, including trailing nil.
---The result is a fresh guest-owned table.
---Nil positions are holes, not valid persistent Data elements.
---@param ... TC.GuestValue Original ordered argument tuple.
---@return TC.Tuple values New tuple table with exact n.
function table.pack(...) end

---Return positions i..j exactly, including nil holes.
---Omitted or nil bounds default to 1 and #t, not t.n.
---Use explicit packed.n to retain trailing nil.
---An empty range returns zero values.
---Native index and stack limits apply, without a mod tuple ceiling.
---@param t TC.GuestTable Guest-owned table. This table can be sparse.
---@param i? integer Start, default 1. Native integer-index limits apply.
---@param j? integer End, default native #t. Native integer-index limits apply.
---@return TC.GuestValue ... Exact requested range, possibly empty and nil-bearing.
function table.unpack(t, i, j) end

---This is the identical function to table.unpack, with the same stable table function label.
unpack = table.unpack

---Join a native sequence slice. Its selected elements must be strings or numbers.
---Numbers use native conversion. Temporary output has no mod byte or work ceiling.
---@param t TC.GuestTable Guest table with strings/numbers at each selected index.
---@param sep? string Separator. Omission or nil means an empty string.
---@param i? integer First position, default 1. Native integer-index limits apply.
---@param j? integer Last position, default native #t. Native integer-index limits apply.
---@return string text Joined bytes. An empty range gives an empty string.
function table.concat(t, sep, i, j) end

---Insert into a native guest sequence. The helper moves later slots.
---It returns no values. The two-argument form appends.
---The three-argument form inserts at pos.
---
---Native index and argument rules apply. There is no mod temporary-growth quota.
---@param t TC.GuestTable Mutable guest table using native sequence borders.
---@param pos integer Position 1..n+1 for the three-argument form.
---@param value TC.GuestValue New value. Nil uses native table insertion behavior.
---@overload fun(t: TC.GuestTable, value: TC.GuestValue)
function table.insert(t, pos, value) end

---Remove a value with native table.remove behavior. The helper shifts later slots.
---A present sequence position returns exactly one removed value.
---The pinned engine returns zero values for empty or out-of-range removal.
---It does not add a nil result to preserve the former wrapper behavior.
---@param t TC.GuestTable Mutable guest table using native sequence borders.
---@param pos? integer Default native #t. Native position and conversion rules apply.
---@return TC.GuestValue ... Exactly one removed value, or zero results for empty/out-of-range removal.
function table.remove(t, pos) end

---Sort the table in place with native table.sort. The helper returns no values.
---Comparator calls have no mod execution or depth quota.
---A comparator can have effects. Failure does not roll back effects or table reordering.
---This rule does not change atomic publication through state or device APIs.
---@param t TC.GuestTable Mutable guest table using native sequence borders.
---@param less? fun(a: TC.GuestValue, b: TC.GuestValue): boolean Optional approved comparator. The default is native less-than.
function table.sort(t, less) end

---These approved helpers operate on immutable byte strings, not Unicode.
---Temporary inputs and outputs have no mod byte, allocation, or work ceiling.
---Native errors and conversions apply except for safe formatting and protected objects.
---String indexing exposes only this approved surface, never hidden host string members.
---Use string.sub(s,...) or s:sub(...). Both forms use the same helpers.
---@class TC.StringLibrary
string = {}

---Read byte length, not Unicode character count.
---@param s TC.StringInput Source byte string or native-coercible number.
---@return integer length Byte count including embedded NUL.
function string.len(s) end

---Slice bytes with native indexes. Negative indexes count from the end.
---The start position is required. Omitted or nil j defaults to string length.
---@param s TC.StringInput Source bytes or native-coercible number.
---@param i TC.Numeric Required first byte index under native conversion rules.
---@param j? TC.Numeric Last byte index, default length.
---@return string text Native slice result without a mod temporary-byte ceiling.
function string.sub(s, i, j) end

---Return each byte in the normalized range.
---Omitted or nil i defaults to 1. The default for j is i (or 1), not string length.
---An empty range returns zero values. Native result-stack limits apply.
---Embedded NUL returns numeric zero.
---@param s TC.StringInput Source bytes or native-coercible number.
---@param i? TC.Numeric First native byte index, default 1.
---@param j? TC.Numeric Last native byte index, default i or 1.
---@return integer ... Byte codes 0..255 in order, possibly zero results.
function string.byte(s, i, j) end

---Construct bytes with native integer conversion. Zero inputs return an empty string.
---@param ... TC.Numeric Byte codes 0..255 after native conversion, subject to native argument limits.
---@return string text Constructed byte string including any NUL values.
function string.char(...) end

---Return byte-oriented native lowercase conversion, not Unicode case folding.
---@param s TC.StringInput Source bytes or native-coercible number.
---@return string text Independent lowercase string value.
function string.lower(s) end

---Return byte-oriented native uppercase conversion, not Unicode case folding.
---@param s TC.StringInput Source bytes or native-coercible number.
---@return string text Independent uppercase string value.
function string.upper(s) end

---Reverse byte order, not Unicode grapheme order.
---@param s TC.StringInput Source bytes or native-coercible number.
---@return string text Bytes in reverse order.
function string.reverse(s) end

---Repeat a string with separators between copies.
---Nonpositive n returns an empty string. Native count conversion and limits apply.
---There is no mod output-size preflight or temporary-allocation quota.
---@param s TC.StringInput Source bytes or native-coercible number.
---@param n integer Native repetition count. A nonpositive value means empty.
---@param sep? TC.StringInput Omitted/nil means empty separator. Native number conversion is permitted.
---@return string text Complete repetition, or empty when n is nonpositive.
function string.rep(s, n, sep) end

---Search with a Lua pattern or a literal string. Native pattern errors apply.
---A negative start counts from the end. Position captures return numbers.
---@param s TC.StringInput Source bytes or a convertible number.
---@param needle TC.StringInput Lua pattern or literal search bytes.
---@param init? TC.Numeric Start position. The default is 1.
---@param plain? boolean True selects literal search without captures. The default is false.
---@return integer first First matching byte on success.
---@return integer last Inclusive final matching byte. An empty match ends before first.
---@return string|integer ... Captures in order, or no additional results without captures.
---@overload fun(s: TC.StringInput, needle: TC.StringInput, init?: TC.Numeric, plain?: boolean): absent: nil # No match returns exactly one nil (absent).
function string.find(s, needle, init, plain) end

---Find the first match of a Lua pattern. Invalid patterns can raise an error.
---@param s TC.StringInput Source bytes or a convertible number.
---@param pattern TC.StringInput Lua pattern with optional captures.
---@param init? TC.Numeric Initial byte index, normally 1. Negative indices count from the end.
---@return string|integer|nil ... Ordered captures, the whole match without captures, or exactly one nil for no match.
function string.match(s, pattern, init) end

---Get a temporary iterator over successive Lua pattern matches. A leading ^ does not anchor this iterator.
---Each step returns the captures or the whole match without captures. The last step returns no values.
---@param s TC.StringInput Source bytes or a convertible number.
---@param pattern TC.StringInput Lua pattern. Position captures return integers.
---@return fun(): ...: string|integer iterator One iterator for this invocation. You cannot save it.
function string.gmatch(s, pattern) end

---Replace pattern matches. A function receives all captures or the whole match without captures.
---A table uses the first capture or the whole match as its key.
---A nil or false result keeps the original text. Other results must be strings or numbers.
---Errors do not reverse previous effects. Stop and fatal host refusal still apply.
---@param s TC.StringInput Source bytes or a convertible number.
---@param pattern TC.StringInput Lua pattern. Native pattern errors apply.
---@param replacement TC.StringInput|TC.GuestTable|TC.Callable Replacement text with native percent substitutions, a guest lookup table or a function.
---@param n? TC.Numeric Maximum matches to process. Omission selects all matches.
---@return string result Complete output bytes.
---@return integer count Number of matches processed, including unchanged matches.
function string.gsub(s, pattern, replacement, n) end

---This helper does native formatting with safe descriptions for %s.
---It supports cdiouxXeEfgGqs and literal percent.
---Native format, width, precision, and operand rules apply without mod output-size admission.
---
---The %s conversion uses safe tostring. The %q conversion requires a string.
---Native numeric domains apply. Temporary nonfinite values are not persistent Data.
---The helper provides no recursive table formatting or arbitrary format extension.
---@param format string Format string with supported conversions only.
---@param ... TC.GuestValue Conversion operands. Each conversion validates its domain.
---@return string text Complete formatted bytes, never a successful truncated prefix.
function string.format(format, ...) end

---These approved math helpers use native conversion, domains, results, and errors.
---Temporary results can be nonfinite. Persistent Data and device arguments still require their documented domains.
---There is no mod work, allocation, tuple, or call-depth quota.
---The library exposes no random, randomseed or fallback to other host functions.
---@class TC.MathLibrary
---@field pi number Read-only native pi constant.
---@field huge number Read-only positive infinity. You cannot store it as Data.
math = {}

---Return the native absolute value.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Absolute value, including native nonfinite behavior.
function math.abs(x, ...) end

---Round toward positive infinity.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Smallest integral value not below x, under native rules.
function math.ceil(x, ...) end

---Round toward negative infinity.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Largest integral value not above x, under native rules.
function math.floor(x, ...) end

---Return the smallest supplied value. At least one operand is required.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.Numeric Remaining operands used by the native comparison.
---@return number result Native minimum of the converted operands.
function math.min(x, ...) end

---Return the largest supplied value. At least one operand is required.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.Numeric Remaining operands used by the native comparison.
---@return number result Native maximum of the converted operands.
function math.max(x, ...) end

---Return the native square root. Native nonfinite results remain temporary values.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native square-root result.
function math.sqrt(x, ...) end

---Return the native remainder with a quotient rounded toward zero, not floor modulo.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param y TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native remainder, including native nonfinite behavior.
function math.fmod(x, y, ...) end

---Split a value into native integral and fractional parts.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number integral Integral part rounded toward zero.
---@return number fractional Native signed fractional part. This is an explicit second result.
function math.modf(x, ...) end

---Return the native sine of an angle in radians.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native sine result.
function math.sin(x, ...) end

---Return the native cosine of an angle in radians.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native cosine result.
function math.cos(x, ...) end

---Return the native tangent of an angle in radians.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native tangent result.
function math.tan(x, ...) end

---Return the native principal inverse sine.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number angle Native principal angle in radians.
function math.asin(x, ...) end

---Return the native principal inverse cosine.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number angle Native principal angle in radians.
function math.acos(x, ...) end

---Return the native inverse tangent of one value.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number angle Native principal angle in radians.
function math.atan(x, ...) end

---Return the two-argument inverse tangent, preserving y,x argument order.
---@param y TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number angle Native quadrant-aware angle in radians.
function math.atan2(y, x, ...) end

---Convert radians to degrees under native rules.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number angle Native angle in degrees.
function math.deg(x, ...) end

---Convert degrees to radians under native rules.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number angle Native angle in radians.
function math.rad(x, ...) end

---Return the native natural exponential. Overflow is not a synthetic E_RANGE error.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native exponential result, which can be nonfinite.
function math.exp(x, ...) end

---Return the native logarithm. Omitted or nil base selects the natural logarithm.
---@param x TC.Numeric Native numeric operand; device finite-value rules do not apply here.
---@param base? TC.Numeric Optional base. Omission or nil selects the natural logarithm.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native logarithm result, which can be nonfinite.
function math.log(x, base, ...) end

---Calculate the hyperbolic cosine with native numeric conversion.
---@param x TC.Numeric Input number or convertible numeric string.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native hyperbolic cosine.
function math.cosh(x, ...) end

---Calculate the hyperbolic sine with native numeric conversion.
---@param x TC.Numeric Input number or convertible numeric string.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native hyperbolic sine.
function math.sinh(x, ...) end

---Calculate the hyperbolic tangent with native numeric conversion.
---@param x TC.Numeric Input number or convertible numeric string.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native hyperbolic tangent.
function math.tanh(x, ...) end

---Calculate the base-ten logarithm with native numeric conversion.
---@param x TC.Numeric Input number or convertible numeric string.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native base-ten logarithm.
function math.log10(x, ...) end

---Calculate the power with native numeric conversion.
---@param x TC.Numeric Input number or convertible numeric string.
---@param y TC.Numeric Exponent for the calculation.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native power.
function math.pow(x, y, ...) end

---Calculate the product of x and two to the power of y with native numeric conversion.
---@param x TC.Numeric Input number or convertible numeric string.
---@param y TC.Numeric Exponent for the calculation.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number result Native product of x and two to the power of y.
function math.ldexp(x, y, ...) end

---Calculate the binary decomposition with native numeric conversion.
---@param x TC.Numeric Input number or convertible numeric string.
---@param ... TC.GuestValue Extra arguments ignored by the native helper.
---@return number fraction Signed fraction of x.
---@return integer exponent Binary exponent such that x equals fraction times two to this power for finite x.
function math.frexp(x, ...) end
