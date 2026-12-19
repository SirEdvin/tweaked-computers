# Tweaked Computers 0.1.26 ALPHA — Programmable drones

## Installation and saves

Use Factorio 2.1 with base or Space Age. Download `tweaked-computers_0.1.26.zip`.
Put the ZIP in the `mods` directory. Do not extract it. Do not install a GitHub source archive.

**Back up the complete save and its matching mods before installation.**
You can upgrade a copy of a 0.1.25 save. The mod adds an empty fleet.
For earlier versions, start a new save. Copy only trusted source text.
For rollback, restore the original save and its matching mods. Do not open an upgraded save with the old mod.

## Your first fleet

1. Research Programmable drones.
2. Connect a Drone Station to electricity.
3. Connect the station to a computer with a red or green wire.
4. Open the station.
5. Register a drone from your inventory.
6. Open the mining or construction example in Reference.

A station has 10 bays by default. Each normal drone starts with 16 cargo slots and a separate fluid tank.
A Drone Dock stores items and one fluid without electricity. Drones can also use compatible chests, tanks and machines directly.

Use `drone_station` to send one command or a sequence of commands.
A drone can explore, mine, move cargo, put an item on the ground, build, remove buildings or configure machines.
A `drone_complete` event can refer to multiple results. Read the results before you acknowledge them.
If you miss an event, use `getResults()`. An unread result keeps the bay occupied until you acknowledge it.

## Limits and safety

- Add `drone_station` to programs that list all peripheral types. Existing methods do not change.
- Drones stay on one surface. Exploration can increase the save size. Enemies can destroy drones.
- Large groups of drones can cause a pause if they start work at the same time. Start smaller groups at different times.
- Run only trusted Lua. Infinite loops can stop the game. Temporary values can use all available memory.
  Recovery Mode cannot interrupt a running program.

[Installation and drone guide](https://siredvin.github.io/tweaked-computers/getting-started/#drone-stations-and-drone-docks) · [Drone Station API](https://siredvin.github.io/tweaked-computers/api/drone-station/)
