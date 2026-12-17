# Live Console

The Console can run one native Lua line without a change to your
saved controller. With an empty cursor, use Ctrl + left
click to open a computer. Select **Console**. Type or paste into the bottom input.
Press **Enter** or **Execute**. The native field supports its normal caret and clipboard
controls. There is **no command history**, multiline continuation, OS or filesystem.

**Run only trusted code.** Console has no mod execution or temporary-memory quota.
An infinite loop can stop the game. Temporary values can use all available memory.
Stop cannot interrupt code that does not return control to the host.

**This is live, not a dry run.** Commands use the existing
[peripheral authority](api/peripheral.md) and affect your real factory.
The saved program can continue running beside the prompt, or remain stopped.
Submitting a command wakes that computer in the shared ready rotation. At most one
program callback or Console command runs per computer per simulation tick, with
fair alternation when both queues have work. An open prompt without submissions
does not schedule empty commands. Queue order and spent credits survive save/load.

The parser first tries the line as an expression. Only if that grammar does not match, it tries the line as statements.
Both attempts share the compilation allowance. A runtime
failure never causes a second execution as statements. Earlier effects remain
committed. Parser fallback does not replay them.

## Try a monitor

Wire a computer NETWORK socket to a monitor NETWORK socket on red. Neither needs electricity.
Use **Peripherals → Red** to find the automatically updated exact logical monitor
name. Replace `tc-monitor-4` below with that name. Return to Console.
Submit each line separately. Do not paste the complete block at once:

```text
p = peripheral.wrap("tc-monitor-4", "red")
print(p.getSize())
p.setCursorPos(1, 1); p.write("Shell test")
size = p.getSize
print(size())
```

`p` and the captured `size` method persist across commands, closing, reopening and game
save/load. Each call checks the original name, generation and wire again.
A removed, regrouped or disconnected peripheral does not silently change targets. A fresh
wrap returns nil if the peripheral is absent. Loading does not replay earlier successful writes.

## Values and output

- The computer has one shared shell environment. Another authorized player can
  use your bindings. Other computers and saved-program locals remain separate.
  Each viewer's unfinished input and native caret are private.
- Expressions display their results. `false` and one `nil` are values. A call
  with no results displays no fabricated nil. `print(false, nil, 3)` emits
  one tab-separated entry and returns no values. `print()` emits an empty entry.
  The Console displays tabs as single spaces. Stored log text keeps its tabs.
- Assignment keeps nonreserved globals. Assignment of nil deletes a binding.
  Locals last only for one submission. For example, `x=5; local y=6`, then
  `print(x,y)`, prints 5 and nil.
- Finite scalars, plain tables with scalar keys, aliases/cycles, authentic
  peripheral facades and their captured methods can be retained. Ordinary API
  Data rules are unchanged. Services that require Data still refuse cyclic or mixed-key tables.
- Local functions can calculate values within a line. User functions/closures,
  library namespaces, reference-valued table keys and host objects cannot be
  retained. `fn=function() end` fails rather than saving executable code.
- Host globals, dynamic loading, host and primitive metatables, and coroutines
  remain unavailable. Reserved library/API names and `print` cannot be replaced.
  Both modes support Lua patterns, string methods and temporary guest metatables.
  Do not retain a table with a metatable.
  [Saved programs](api/language.md) accept exported functions, private helpers and local literal configuration.
  These declarations remain separate from Console. An active program's exported
  `sample` or `start` is not a Console binding. `sample()` cannot call it here.
  Direct calls between exports belong inside that saved program. A Console local
  function with the same name is only a new, unrelated function for that submission.

Every entry starts with elapsed map time `[HH:MM:SS]`, using completed seconds
at 60 simulation ticks per second. Tick 59 is `[00:00:00]`. Tick 60 is
`[00:00:01]`. Hours accumulate: `[24:00:00]`, `[27:04:09]` and `[100:00:00]`
do not wrap at midnight. This is simulation progress, not your PC clock or
computer uptime. Pauses stop this elapsed time. Game speed changes its real-time rate.
Reopening the Console, restarting the computer or loading a save does not change
the timestamps of retained entries.

Each command echo identifies its sequence and submitting player index. Results
and diagnostics have the **Shell** label, separate from saved-source errors.
**Go to source line** remains for saved-program/draft diagnostics, not a shell
line. Follow-off keeps output live without automatic scrolling. Incoming changed
text can clear native selection. Select and copy text between arrivals. Unchanged text is
not reassigned. Enable Follow again to resume automatic scrolling. Command status stays visible.
There is no Refresh action or separate snapshot view.
The history limit is 16,384 bytes in both modes. Each entry uses 16 bytes plus its text and any Shell prefix.
Even an empty entry uses 16 bytes. An entry that cannot fit alone fails without eviction.
Discarded output cannot be recovered. The Console reports truncation even while Follow is off.

## Effects and ownership

Console shares the [base globals](api/language.md#printing-raw-helpers-and-error-transformation)
with saved programs: rawget/rawset/rawlen/rawequal/xpcall, identical unpack and
table.unpack, and `_VERSION == "Lua 5.2"`. Raw helpers never inspect or change API
handles. They preserve transient identity but do not make built-ins or closures
persistable. `a={}; b=a; rawset(a,"self",a)` retains its supported aliases/cycle.
Fatal host-work refusal cannot resume effects through protected calls or fault the saved program.

All added names are immutable globals. Lexical locals and parameters can shadow them.
If an older scratch root used a newly reserved name (such as `rawset` or `_VERSION`),
evaluation reports named `E_UNSUPPORTED` before command effects. The old graph stays unchanged. It is never silently shadowed or deleted. Nested table fields are unaffected.
Use the existing two-step Reset Shell only when you are ready to discard that scratch
environment. It does not alter saved source, application state, program or old logs.

A command stages its scratch values and publishes the complete new graph only
when execution and retention validation succeed. A failing command keeps the
previous graph. This is **not a transaction across peripherals**. Earlier KV,
configurator, monitor and explicit application-state writes remain. Printed output also remains.
Ordinary shell errors do not fault the saved program.

Synchronous [computer](api/computer.md), [monitor](api/monitor.md),
[KV](api/kv.md), [logic](api/logic.md), [configurator](api/configurator.md) and
[Recipe Searcher](api/recipe-searcher.md)
operations keep their signatures and live checks. `computer.getState/setState`
explicitly address the real application state, not scratch globals.
Handler-based `on/off/after/every/cancelTimer/stop` and logic
`subscribe/unsubscribe` are unavailable in Console, including addressed calls and
captured methods. Use a saved handler program or explicit UI lifecycle actions.

Shell logic output and monitor synchronization selection have their own owner,
separate from the program run. A stopped computer can retain a shell
output. Normal monitor selection exclusivity also applies between a shell and
its own program. Failure/reset releases only shell-owned transient resources,
not a later program-owned output. Model and database contents are not erased.

## Lifetime and limits

| Action | Committed shell values | Pending work / resources |
| --- | --- | --- |
| Close/reopen, save/load, late join | Retain | No replay. Execution rechecks opened Console authority. |
| Successful Run / Apply or explicit Stop | Clear | Cancel old session and release its transient ownership |
| Confirmed Reset Shell | Clear | Cancel shell work only. Saved program/state/source keep running unchanged. |
| Failed activation or automatic program fault | Retain | No shell reset |
| Custom electrical cycling | Retain | No cancellation, pause or output clearing. Electricity is not an execution gate. |
| Mining/replacement, cloning, blueprint/settings transport | No transfer to new physical identity | New computer starts without the experiment |

The two-step **Reset Shell → Confirm Reset Shell** is separate from Maintenance's
**Reset State**. Reset Shell does not erase older Console logs. Unknown future
shell schemas are refused with data intact while compatible saved programs remain
usable. Back up the complete save and matching mod archive before upgrading.
Rollback requires both backups. The old runtime cannot automatically downgrade new compiler or ledger data.

[Effective limits](api/limits.md) include:

- 4,096 command bytes
- 16,384 encoded value units, including references and metadata
- 16 levels from the root to a newly discovered table or binding
- 16,384 pending bytes, including command text, session names and 40 bytes per command
- 64 retained session records world-wide.
 An admitted session occupies a slot until Reset Shell,
Run/Apply or Stop, even if its current values are empty. Encoding charges 16 units
per scalar/reference/metadata item plus string bytes. This is not measured host
memory. The first path to a table determines its depth. Repeated references do not increase that depth.
When the command queue is full, the editor keeps your draft. Submit the command again after a pending command finishes.
Ordinary temporary values have no mod tuple, table-growth, allocation, or recursion-depth quota.
A command can use a large temporary value if its final retained graph satisfies every graph limit.
Final graph refusal retains the previous graph. Earlier external effects remain committed.
Oversized or CR/LF input is rejected, retaining the previous draft.

The shell and program use one computer ledger and one rotating scheduler, not
separate budgets. When both have work, they alternate, with at most one executable
item per computer per actual tick.
Preparation includes validation, environment construction, and retained graph reconstruction.
Earlier spending can delay preparation when its refused charge prefix fits the full current source and host allowances.
Pending commands retain their identity and order, without echo or graph publication. Accepted preparation charges remain spent.
Preparation that cannot fit fresh allowances fails. Every attempt checks current Console authority.
Once execution begins, an error never repeats the command or its earlier effects.

## Verification boundary

Packaged contract tests use real native compilation/services and explicit table
GUI mocks. Separate-process cold checks exercise values, binding identity,
pending order, spent credits and once-only effects beside a running controller.
Those headless tests alone do not establish connected multiplayer or native keys.
Historical native-client acceptance exercised Console input/workflows in base and
Space Age, including representative 800×480/1280×720 cases and base 75%/100% UI
scales. Two real base clients verified late joining after effects, independent
drafts/carets, conflicting submissions and a separate-process server restart
without observed replay or desync. Space Age connected joining is not claimed.
The clients used llvmpipe software rendering, not representative GPU performance.
The feature PR records the reviewed evidence. See the repository's
`docs/console-shell-validation.md` for the isolated client and late-join procedure.
Those historical results do not establish acceptance of the trusted-runtime replacement.
