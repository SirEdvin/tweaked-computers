# 0.1.25 ALPHA — Recovery Mode and trusted Lua

**Start a new save.** This version cannot load or convert saves from earlier versions, including 0.1.24.
Recovery Mode does not change the save format.

## Before installation

1. Back up the complete save and the matching mod set.
2. Use the original mods to open a copy of the old save.
3. Copy trusted program source to a file outside the game.
4. Install `tweaked-computers_0.1.25.zip` for Factorio 2.1. Space Age is optional.
5. Keep the ZIP intact. Do not use the GitHub source archive.
6. Start a new save.
7. Transfer the source to the new computers.
8. Remove `power_restored` registrations and references to obsolete limit fields.
9. Check the wiring and device names.
10. Validate each program before you run it.

To go back, restore the original save with its matching mods. Do not use the old mod with the new save.

## What changed

- Recovery Mode prevents programs and Console commands from running after a restart. The factory continues to operate.
- The scheduler selects computers with work ready to run. Each callback has its own work limit.
- If a queue is full, the computer keeps running. It keeps earlier events and rejects the new delivery.
- Maintenance shows lost events by type and limit. The Console combines warnings. The mod does not send lost events again.
- Programs can use more native Lua syntax and helper functions. Save persistent values explicitly with `computer.setState`.
- Data operations use limits on total bytes, depth and work. Check `computer.getLimits()` before you transfer a program.

## Repair a program

**WARNING: Run only trusted code.** An infinite loop can stop the game. Temporary values can use all available memory.
Recovery Mode cannot interrupt running code. You can lose unsaved work.

1. Switch on **Recovery Mode** in the startup settings for mods.
2. Restart Factorio.
3. Load a copy of a supported save.
4. Open the computer with Ctrl + left-click.
5. Correct the source in **Editor**.
6. Select **Save**.
7. Select **Run** or **Apply** to replace the suspended program.
8. Save the game under a new name.
9. Switch off **Recovery Mode**.
10. Restart Factorio.
11. Load the repaired save.

## Test scope

Headless checks use Factorio 2.1.23 with base and Space Age.
The recovery tests used matching 2.1.25 clients and local servers in both editions.
They checked the warning, disabled Console, event counts and callback order after a restart.
These checks do not cover every mod combination or network configuration.
