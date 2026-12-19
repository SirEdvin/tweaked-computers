# Radar workloads, progression and recovery

Use the [generated modem reference](api/modem.md) for calls, fields and routing.
These operational notes preserve the workload and balance context. They do not
claim new timing, graphical or multiplayer acceptance.

## Lost messages

A successful `transmit` does not confirm delivery. A full inbox rejects only the incoming `modem_message` for that registration.
Other recipients can still receive their messages. The host does not retry a rejected delivery.
A request that fails before transmission sends no messages.

Check **Maintenance** on the receiving computer for losses by event type and limit.
The Console combines warnings at intervals of at least 60 simulation ticks.
Read the current device state before you repeat an action.

## Competing factory workloads

The packaged competition scene combines four 6×6 charts and one maximum-size
transmission to eight handler registrations every 15 ticks.
It also includes a live Logic controller that polls every 15 ticks.
If the host cannot sample an input, the run can fail with `E_BUSY`.
The host clears outputs that the failed run still owns.
A full event queue does not stop sampling or clear outputs.
Reduce the load before you restart the controller. Headless publication
intervals and a 30 FPS recording are not measured client FPS.

## Space Age progression

With Space Age 2.1.23 enabled, research **Interplanetary radar modems**. Research
requires exactly automation, logistic, chemical, production, utility and space
science. It requires 500 units, with one of each pack per unit, at 30 seconds.
No military or planet-specific pack is required. Prerequisites are circuit computers and the production,
utility and space-science technologies. The recipe is initially disabled and
unlocks with research. Reconciliation preserves an already researched force's
unlock without granting research to others.

Craft one radar, 20 steel plates, 20 processing units and 10 low-density structures
in 10 seconds. The advanced radar consumes 1 MW, uses a 5×5 footprint and about
1.5× native radar visual scale. These are initial balance choices, not measured
balance claims. Scanning radii remain native. Body, shadow, integration/reflection
and wire contact transformations reference installed native assets. No Factorio
assets are bundled. See [transformation provenance](radar-native-assets.md).
The advanced entity retains the pinned native 300 kW heating requirement on
freezing surfaces, separately from its 1 MW electrical consumption.

## Upgrade and recovery

You can upgrade a copy of a 0.1.25 save. For earlier versions, start a new save.
Keep the original save and its complete mod set together.
For rollback, restore both from the same backup. Do not downgrade a new save.
Removal of Space Age can cause data loss. Advanced entities and research can disappear.
The host retains unsupported modem data without activation and reports `E_UNSUPPORTED`.
