# Installation, crafting and wiring

## Install safely

In a build with the [Factoriopedia Interface](api/factoriopedia-interface.md), that device shares Recipe Searcher
research. Each 1×1 device requires 10 steel plates, 5 advanced circuits and 2 processing units.
Crafting takes 2 seconds. No electricity is needed. Connect its Network body to the computer's red or
green Network. Ordinary opening shows identity/status. Queries are read-only guest
calls, not a catalogue GUI. No item/fluid input is needed.

**You can upgrade a copy of a 0.1.25 save.** For earlier versions, start a new save.

1. Back up the save and its mod configuration. Keep that backup outside the active
   save slot. Device removal or destruction is not a backup strategy.
2. In Factorio's Mods screen, find **Tweaked Computers** (`tweaked-computers`) on
   the Mod Portal. Select **0.1.26 ALPHA**. Enable it. Restart when prompted.
   This version accepts all Factorio 2.1 patches. Stay on 0.1.14 for Factorio 2.0.77.
3. For manual installation, download `tweaked-computers_0.1.26.zip` from the
   [alpha release](https://github.com/SirEdvin/tweaked-computers/releases/tag/alpha-0.1.26)
   page. Put it in your Factorio
   user-data `mods` directory without unpacking it. Remove conflicting duplicate
   versions. Enable the mod. Restart Factorio. The ZIP's internal folder must match its
   numeric version. GitHub's automatic source archives are not installable mod ZIPs.
   Record the exact engine/mod versions when reporting a bug.
4. Start a new save or load the copy of your 0.1.25 save.
   Tested engine: **2.1.23**. Base alone works.
   Space Age is optional, not a required dependency. Expansion settings and quality
   names require their corresponding installed prototypes. This guide does not
   claim other Factorio 2.1 patches or arbitrary mod combinations are verified.

Since 0.1.21, the mod runs trusted native Lua. It has different execution and migration rules from 0.1.20.
Read [the upgrade warning](lifecycle.md#upgrading-to-trusted-native-lua) before you transfer source text.
Since 0.1.20, the website and in-game Reference come from one public typed Lua library.

Since 0.1.19, saved programs require function declarations only. Before you run legacy
table-form source, rewrite it manually. There is no automatic conversion.
Computers and displays work without electricity. Drone Stations need electricity for drone work. Native radars and
speakers still require supply. Scheduling benchmarks are incomplete and
performance/scaling is unverified. The wider 2.1 dependency range from 0.1.18 is
retained, not a claim that every patch was tested.

**0.1.17 breaking computer-storage change:** computer items are plain hardware.
Ordinary pickup/replacement loses computer contents, and old programmed item
payloads are ignored without import or recovery. Placed computers, active programs,
private drafts and KV/monitor data are not reset. Back up the complete save and
matching mod archive first. For rollback, restore both, not only the old mod.
Use [source-only copies or qualifying stopped undo](lifecycle.md#undo-and-redo)
when preserving a program or a removed computer's saved state.

0.1.17 also adds elapsed Console time, demand-driven monitor maintenance,
native-only Factoriopedia/Production Statistics and [Dashboards](dashboard.md).
Optional `factorio-charts >= 1.2.0` supplies upstream line charts and duration bars.
Without it, Dashboard labels/buttons work and accepted datasets remain retained.
Controlled 2.1.23 base/Space Age native-client and connected-peer checks supplement
packaged/cold/upgrade checks. They are not exhaustive mod-pack or GPU certification.
Keep the pre-upgrade save and matching mod ZIPs together for rollback. Do not
downgrade a newly saved world. Synchronization of an old save can select its old mod again.

The historical migration evidence summarized here is **headless-only** on 2.1.23. Keep the pre-conversion save, 2.0.77
engine and matching mod ZIP for rollback. Do not downgrade a converted save.
The following graphical, audio and connected-client checks were performed on
**2.0.77**. They were not repeated on 2.1.23.
Artwork and live charts have isolated software-rendered base/Space Age checks.
The Console has native workflow checks in both modes and real base two-client
late-join/cold-server checks. Recipe Searcher appearance and Ctrl-click transfer,
held-modifier and monitor-touch checks cover both native clients. Connected recipe
query checks cover base. The new campaign adds native inspector/Reference and
independently recorded speaker audio checks, plus actual two-client fresh/cold
radar/speaker/inspector cases in both modes, not exhaustive multiplayer certification.
Read the [alpha warning](index.md#alpha-warning). Keep backups before upgrades.
Unknown saved formats are retained for recovery, not automatically reset.
Version 0.1.5 adds automatic buffered monitors, all complete rectangles up to
6×6 and optional synchronized groups. Existing walls may merge without tile
changes. Absorbed names detach. Changed character dimensions clear contents.
Keep the pre-upgrade save and old mod ZIP for rollback. Do not downgrade a new
presentation record in place. Broader client validation remains part of alpha review.
Version 0.1.6 adds [live Map budgets](api/limits.md#live-mod-settings), fivefold
defaults and [dirty-cell chart animation](monitor-animation.md). Higher budgets
can reduce UPS. The measured two-tick publication cadence is not a universal
30-FPS guarantee. Replace the old chart with the complete new example to use
its shared-phase, all-screen updates.
Version 0.1.7 adds the selected Foundry family, connected-subpixel curves and
monitor component reuse without increasing those budgets. It does not promise
60 UPS or smooth GPU-backed animation in arbitrary factories.
Version 0.1.8 adds the [live Console](console.md): one-line Lua with real factory
effects and shared save-backed scratch values. There is no command history and
user functions cannot be retained. Run/Apply, Stop or confirmed Reset Shell clear
scratch values. Closing/reopening and save/load keep them. Keep a pre-upgrade
save and matching ZIP rather than downgrading a save containing shell state.

Version 0.1.9 adds Recipe Searcher, recipe circuit signals, monitor stacks of 50,
readable Console tabs and preserved native Ctrl-click behavior. Logic input and
discovery/binding require explicit `"red"` or `"green"`. Update old `"both"`
subscriptions before you run them. Invalid retained subscriptions fault before
callbacks and release their owned output without replay or silent translation.
The output is still one shared bank mirrored onto both colors. Shared work/Data
budgets are unchanged and can still refuse queries or independent subscriptions.

Version 0.1.10 adds [plain exported function programs](api/language.md) and keeps
the separate Console. Validate and Save do not
execute a new program. Run/Apply explicitly activates it. The new
[world-maintenance Map setting](api/limits.md#maintenance-and-shared-headroom)
defaults to 200000, inside the unchanged shared host budget. Raising it is not
a speed control or a guarantee that a busy factory will keep 60 UPS. Per-computer
fault diagnostics no longer overwrite each other's run/revision identity.
Keep the pre-upgrade save and matching 0.1.9 ZIP. Do not downgrade a save after
adopting declaration-form source. This release does not add a new connected
multiplayer or hardware-performance certification.

Version 0.1.11 adds [read-only peripheral inspectors](inspectors.md),
[radar modems](api/modem.md), [vanilla speaker audio](api/speaker.md) and
[guarded Lua helpers](api/language.md#printing-raw-helpers-and-error-transformation).
Both native carriers keep their original GUI, circuits and mining result.
Hidden radar radio links never grant discovery authority, and hearing sound never
grants speaker control. The optional interplanetary radar has separate Space Age research.

In this build, built-in names are reserved for all top-level declarations.
This restriction does not apply to body locals, parameters or nested fields. An older colliding
active declaration faults at synchronized reconstruction while preserving exact
source/state. Rename the declaration. Select Save. Then select Run. An older colliding
Console root returns named `E_UNSUPPORTED` before effects and keeps its graph.
Confirmed **Reset Shell discards all scratch values**, not only the colliding name.
It does not erase saved source, application state or old logs. Inspect needed
data in a pre-upgrade backup first. Copy that data before Reset Shell. Do not use Maintenance Reset State as a
substitute. Keep the pre-upgrade save and matching 0.1.10 ZIP for rollback rather
than downgrading the upgraded save in place.

Version 0.1.12 shows inspector structure immediately, even when a data query is
waiting. Logic input colors and own output update independently. A failed refresh
keeps any previous complete view explicitly stale. Configurator unique counts
still require both target traversals and are never partial totals. Long UI
instructions now live in tooltips and Reference. Old open windows may close once
after upgrade. Reopen them. Computer drafts, source, state and peripheral data
are retained. Keep a pre-upgrade save and matching 0.1.11 ZIP for rollback.

Version 0.1.13 removes catalogue-wide admission estimates from logic input reads
and Recipe Searcher product/category queries. Adding unrelated recipes, items or
qualities no longer makes a small input query unaffordable. Actual result limits,
validation, live ownership checks and shared work/Data budgets remain unchanged.
Before you upgrade, back up the save. Keep the matching 0.1.12 ZIP.

Version 0.1.14 reads complete native circuit inventories in native order, without
mod-defined signal/filter/output-slot ceilings. Missing signal type means item.
Missing quality means normal. Update programs that assume sorted arrays or explicit
default fields. Native output slot bounds, validation, authority, ownership and
ordinary guest/persistence budgets still apply. Existing subscriptions, queued
events and native output owners survive without restarting programs. Empty-ground
Ctrl-click does nothing. Recover retained drafts through a computer's Maintenance tab.
Keep the pre-upgrade save and matching 0.1.13 ZIP. Do not downgrade the upgraded save.

## Research and craft

Use these shapes to identify devices in the 0.1.24 [CC peripheral family](artwork.md):

- Computer: CC:Tweaked computer with a black screen
- Database: disk drive with a floppy disk
- Monitor: bracketed flat glass
- Logic: three redstone relays
- Configurator: inventory manager joined to a crate
- Recipe Searcher: geo scanner with a radar dish.

Item icons match these bodies. Native circuit computers research shows the computer. Recipe
Searcher research shows the geo scanner. Wires attach to the antenna rings of each device.
Footprints, ports, costs and unlocks below do not change. Older archives keep their original
artwork and remain immutable.

Research **Native circuit computers** (`tc-circuit-computers`) after
`circuit-network` and `advanced-circuit`. It costs 100 automation + logistic
science-pack pairs at 30 seconds each and unlocks the original five recipes. Existing
researched forces receive missing unlocks on a mod configuration change.
All recipes make one item in 2 seconds and use base materials even with Space Age.
These are initial balance values.

Version 0.1.9 includes separately researched **Recipe Searcher**
(`tc-recipe-searcher`). Its exact direct
prerequisites are `tc-circuit-computers` and `utility-science-pack`. It costs 200
units at 60 seconds per unit. Each unit requires one automation, one logistic and one utility pack.
This technology does not use chemical or production packs. One device crafts in
2 seconds from 10 steel plates, 5 advanced circuits and 2 processing units. Its
1×1 body needs no electricity. Circuit Computers alone never unlocks
it, including when installing into an already-researched factory.

Fresh monitor items stack to 50. Native tags, labels and quality must match to
stack data-bearing items. Different settings do not silently merge. Computer and KV
items remain stacks of one. Mining retains monitor settings/palette, not a
portable copy of the previous logical screen buffer.

| Device / recipe ID | Iron plate | Copper plate | Electronic circuit | Advanced circuit |
| --- | ---: | ---: | ---: | ---: |
| Computer `tc-computer` | 10 | 5 | 10 | 2 |
| KV database `tc-kv` | 8 | 0 | 5 | 2 |
| Monitor tile `tc-monitor` | 4 | 2 | 5 | 0 |
| Logic handler `tc-logic` | 6 | 0 | 8 | 0 |
| Configurator `tc-configurator` | 8 | 0 | 8 | 2 |

The devices in this table need no electricity or power helper. Electrical cycling
does not pause their programs, cancel accepted work, clear outputs or blank
monitors. KV expiry still follows simulation ticks. Native radar, programmable-
speaker and vanilla factory targets keep their own electricity requirements.
Native radar/speaker active methods can still report `E_UNPOWERED`.

## Drone Stations and Drone Docks

Research **Programmable drones** after Circuit Computers, Robotics and Fluid handling.
Each recipe takes 2 seconds.

| Product | Ingredients |
| --- | --- |
| Drone Station | 2 steel chests, 1 storage tank, 10 advanced circuits, 10 batteries |
| Drone Dock | 2 steel chests, 1 storage tank, 5 steel plates |
| Programmable drone | 1 flying robot frame, 4 advanced circuits, 2 steel plates |

Open either building to use the 96 inventory slots. Connect a pipe to the flange for one fluid.
The panel shows the fluid and the quantity in the tank. Each tank holds 25,000 units.
Storage needs no computer or electricity. The dock has no Network socket.

Connect the station to a computer with red or green wire for drone work.
Supply electricity to the station. The buffer holds 10 MJ.
The amber lamp indicates an empty buffer or a drone that waits for power.
The green lamp indicates stored energy when no drone waits for power.

### Register and retrieve a drone

1. Put a drone in your character inventory.
2. Open the station.
3. If the panel shows a quality list, select the drone quality.
4. Select **Register drone**.

The station removes one item from your inventory. The drone gets a new ID.
A drone item in warehouse storage does not occupy a bay.
The startup setting `tc-drones-per-station` sets the number of bays. The default is 10.
If you decrease the number, registered drones keep their bays. New drones need a free bay.

To retrieve a drone, first recall it. Remove all items and fluid from the drone.
Acknowledge the last result. Select the drone ID in the station panel.
Select **Retrieve drone**. You get one item of the same quality. The old ID is no longer valid.

### Send orders and read results

Use `peripheral.find('drone_station', 'red')` for a station on the red wire.
Use `getFleet()` to read the drone IDs. Use `submit` with one ID and one command or a sequence of commands.
The station checks all commands before it accepts the order. The returned ticket identifies the order, not a result.
The station keeps the order if you stop the computer or disconnect the wire.

Open the station to see the drone IDs, tickets and power waits. Check the sample tick before you use these data.
Deployment and docking each use 10 kJ. The station pays 20 kJ per tile for flights in sections of 32 tiles or less.
A drone can finish a paid section without power. It waits for power before it starts another section.
Use `cancel(ticket)` to stop the remaining work. Cancellation does not reverse completed work.

Use `getResults()` to read all results. Use `getResults(ticket)` to read only the result for that ticket.
The `drone_complete` event gives the number of orders that ended at one station on one tick.
A full event queue can lose the event. The station keeps the results.
Any connected computer with access to the station can read and acknowledge results.
Use `acknowledge(ticket)` after you read the result. This removes the result for all computers.
Only then can you send another order to that drone or use the bay of a destroyed drone.

### Inspect the area near a drone

Use `getDrone(id)` to read the position, cargo, tank, order and effective limits.
Deploy the drone before a scan. Use `scan(id, 8)` to find targets within 8 tiles.
For example, use `scan(id, 8, {name='iron-ore'})` to find iron ore.
The nearest targets come first. The target ID determines the sequence for equal distances.
If the complete result is too large, the call fails. Decrease the radius or use a filter.

Use `getTile(id, position)` for a tile in generated terrain. Use `inspect(id, target)` for stores, fluid ports and recipes.
Use `inspectInventory(id, target, 'cargo')` for occupied warehouse slots.
A docked drone can inspect only its own station. Use `getFleet().station` for the target ID.
The ID of a removed target is not valid for its replacement.

Scans do not generate terrain. A flight can generate new chunks near the drone and increase the save size.
The drone waits for the terrain before the station pays for the next flight section.

### Load and unload a drone

A normal drone starts with 16 cargo slots and a separate tank for 1,000 fluid units.
Each worker robot cargo bonus point adds 4 slots and 250 fluid units.
Each drone quality level above normal adds the same capacity. The base game does not require the Quality mod.
If capacity decreases, you can still unload the excess cargo. Empty the excess slots before you load more cargo.

The base flight speed is 0.25 tiles per tick. Each quality level adds 10% of the base speed.
Worker robot speed research adds its percentage of the base speed. Speed changes apply to the next flight section.

Use `take` to load items. Use `put` to unload items. Specify the item count, not the stack count.
Use `cargo` for a chest, station or dock. Supply `input` or `fuel` on a machine.
Collect products from `output`. Use `modules` to install or remove modules.
Use `loadFluid` or `unloadFluid` with the port index from `inspect`.
Check the port again after a recipe change. A drone cannot mix different fluids.
Each successful transfer uses 10 kJ. A failed transfer does not reverse earlier transfers.

### Supply a machine

Use `setRecipe` to select an unlocked recipe on an empty assembler. Omit `recipe` to remove the selection.
Stop production first. Remove the items and modules. Drain the fluid ports.
A recipe lock, circuit control of the recipe or remaining production progress prevents the change.
The drone does not change circuit settings.

### Mine a solid resource

Deploy the drone. Use `scan` to get the target ID of a finite solid deposit.
Use `mine` with a positive number of base cycles, `full` or `depleted` as `until_condition`.
The first stop condition ends the command. A different condition causes a failure.
Read `cycles` in the result for the number of completed base cycles.

The mining speed is 0.25. Active mining uses 90 kW from the station in sections of 15 ticks or less.
One iron ore cycle takes 4 seconds and uses 360 kJ. A power loss stops progress after the paid section.
Each completed uranium cycle uses one unit of sulfuric acid from the drone tank.
Mining productivity gives extra items at no extra cost. Each drone keeps fractional credit separately for each resource type.
This credit stays after cancellation and when you load the save. The cargo must have space for all products, including bonus items.
The drone cannot mine a fluid deposit or a resource with random products.

### Build or remove an entity

Use `place` with one building item, its quality, the center position and a cardinal direction.
Use `north` for an empty assembler or a building that cannot turn. The position must be on the building grid.
The drone can place chests, assemblers, furnaces, tanks, drills, beacons, labs, boilers, inserters, transport belts, electric poles and pipes.
It cannot build on a ghost or move an obstacle. A successful placement uses one item.
Use a separate order to get the new target ID from `placed`.

Use `remove` for a tree, a mineable rock or a permitted building of your force.
The drone cannot remove a resource, protected equipment or a Drone Station or Drone Dock.
Stop active machines. Drain fluids. Empty belts and inserter hands.
Keep an empty cargo slot for each stack in the building and each possible product stack.
`full` indicates insufficient space. `blocked` can indicate a collision or a protected target.
`out_of_reach` indicates that the drone must move first. Each successful operation uses 10 kJ.

### Remove a building or recover a drone

Empty the warehouse. Drain the tank. For a station, clear all bays and results.
Select **Remove building**. This control prevents accidental removal of a loaded building.

If the station is destroyed, docked drones drop as items. Deployed drones keep their cargo but lose their orders.

If an enemy destroys a drone, look for its items at the crash site. The fluid is lost.
The station keeps the result of an interrupted order. Acknowledge the `destroyed` result to release the bay.
Recovery Mode stops flight and work. An undamaged drone can continue its paid flight when normal operation resumes.

1. With an empty cursor, press **Ctrl + left-click** on the stranded drone within reach.
2. Open a station with a free bay on the same surface and in the same force.
3. Check the drone ID on the **Adopt** button.
4. Select **Adopt** to keep the drone ID and cargo.

## Recognize the devices

The world sprites and inventory icons use the same industrial forms:

| Device | Look for |
| --- | --- |
| Computer | Green folded-steel desk with inset controls and a low display |
| KV database | Offset cartridge stack with exposed service handles |
| Monitor | Flat bracketed dark glass with unchanged bezel contacts |
| Logic handler | Long ceramic-terminal rail with Input / Network / Output sockets |
| Configurator | Open caliper and dial with a separate Factory targets socket |
| Recipe Searcher | Low scanner sled with a copper optical bridge |

The small Network diamond and Factory targets crosshair supplement the device
shape and socket position. Their colors do not restrict which wire color you use.
A stopped computer has a grey dash. A running computer has an alternating amber
beacon. Green means an available custom peripheral. An amber slash means physically unavailable.
A tiny red cross means fault. Monitors use compact bezel dots. These status cues are
not deconstruction markers and do not replace the native removal X. The body
keeps its identity in every state. Native appearance remains part of alpha review.

## Direct device wiring and role sockets

Connect red or green wire directly to the visible computer, database or monitor.
Its hover name identifies that device, not a separate NETWORK tile. The monitor's
wire contacts are on its bezel. Select the main body to rotate, mine or mark the
whole device. There is no separately placeable Network block.

Logic has separate named Input and Output sockets around its central Network
connection. Configurator has a separate Factory targets socket beside Network.
Those auxiliary sockets cannot be mined or operated independently. North-facing
roles run left to right. East rotates clockwise, south reverses and west rotates
counterclockwise. Rotation keeps existing native role wires.

With an empty cursor and no open GUI, hover the main body. Use your game's
Rotate / Reverse rotate controls (normally R / Shift+R). These follow the game's
bindings. They do not open a workspace. Square bodies turn a quarter-turn.
Rectangular combinator bodies use the engine's half-turn behavior. Choose a
perpendicular orientation while placing the item. A held wire, item, ghost or
an auxiliary socket is not an empty-cursor body rotation. The engine may briefly
show “Not operable” after the forwarded rotation. The body has still turned,
but its native combinator configuration remains deliberately unavailable.

| Device footprint, north-facing | Connection layout |
| --- | --- |
| Computer, KV, monitor, Recipe Searcher: 1×1 | Network directly on device |
| Logic: 3×1 | Input / Network on device / Output |
| Configurator: 2×1 | Network on device / Factory targets |

Each role has separate red and green connectors. There are **no internal wires**
between roles. Cable color and role-marker color are unrelated.

- NETWORK: computer discovery through mod-owned NETWORK ports and the exact
  supported native radar/speaker sockets. Computers relay it but are not callable
  peripherals. Vanilla poles and other machines do not relay discovery. Hidden
  radar radio links never grant it. Ports do not emit a computer-message signal protocol.
- INPUT: read native factory circuit signals through a logic handler.
- OUTPUT: the logic handler's one programmed bank contributes equally to red and
  green. External contributions on each color can still differ.
- TARGETS: the configurator reaches factory circuit-control settings. Vanilla
  same-color wire relays work here, but isolated native combinator connectors do
  not bridge each other.

Use one uninterrupted color for each path. A red wire into a relay and green wire
out is not discovery. The same device can separately appear on both colors.
Shared database/display contents do not bridge wires. Force and surface must match.
For a merged monitor, connect a NETWORK wire to any member. Shared display
geometry does not make unwired members relay each other's networks.

Next: [your first controller](first-controller.md). If a device is missing, use
[Peripherals and troubleshooting](troubleshooting.md).
