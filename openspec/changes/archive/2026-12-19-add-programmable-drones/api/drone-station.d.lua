---@meta

---This ID identifies a drone, not a bay number. Adoption preserves the ID. Item retrieval retires it.
---@alias TC.DroneId string

---This ID identifies one accepted order. A ticket never gives access to a station.
---@alias TC.DroneTicket string

---This ID identifies a specific observed entity on the station surface. Replacement invalidates the ID.
---@alias TC.DroneTarget string

---These are physical stores, not arbitrary native inventory numbers.
---Use cargo for a warehouse or chest. Use modules for module installation and retrieval.
---@alias TC.DroneStore 'cargo'|'input'|'output'|'fuel'|'modules'

---This record identifies an item. Use the exact installed prototype name.
---@class TC.DroneItem
---@field name string Item prototype name.
---@field quality? string Installed quality. The default is normal.

---This record describes one occupied slot. The station never gives a program a native stack.
---@class TC.DroneStack
---@field slot integer Positive one-based slot index.
---@field name string Item prototype name.
---@field quality string Actual item quality.
---@field count integer Positive stack count.

---A tank contains one fluid at a time.
---@class TC.DroneFluid
---@field name string Fluid prototype name.
---@field amount number Positive fluid amount in Factorio units.
---@field temperature number Actual temperature in degrees Celsius.

---An empty port has no fluid field. A port can have a filter when it is empty.
---@class TC.DronePort
---@field index integer Positive local fluid storage index. Inspect the machine again after a recipe change.
---@field capacity number Current capacity in fluid units.
---@field direction 'input'|'output'|'both' Permitted direction relative to the target.
---@field filter? string Required fluid name if applicable.
---@field fluid? TC.DroneFluid Current contents when present.

---This record identifies a recipe and its quality.
---@class TC.DroneRecipe
---@field name string Recipe prototype name.
---@field quality string Selected quality name.

---These fields describe one local observation. An observation does not reserve the target.
---@class TC.DroneObservation
---@field target TC.DroneTarget Opaque entity ID for subsequent local checks.
---@field position TC.Position Current world position in tiles.
---@field name string Entity prototype name.
---@field type string Native entity type.
---@field quality string Actual entity quality.
---@field remaining? number Remaining resource amount for a resource.

---This record gives the accessible stores and current recipe of a local target.
---@class TC.DroneInspection: TC.DroneObservation
---@field stores TC.DroneStore[] Available item stores in name order. An empty array indicates none.
---@field ports TC.DronePort[] Accessible fluid stores in index order. An empty array indicates none.
---@field recipe? TC.DroneRecipe Current recipe if present.
---@field crafting boolean True if the machine has a craft in progress.
---@field can_set_recipe boolean True if the target permits explicit recipe selection at inspection time.

---All supplied filters must match. An empty map selects all visible local targets.
---@class TC.DroneFilter
---@field name? string Exact installed entity name. Omit for all names.
---@field type? string Exact native entity type. Omit for all types.

---The station deploys a docked drone or returns a deployed drone to its bay.
---Recall retains the cargo. A docked drone can exchange cargo with its own station.
---@class TC.DroneBayCommand
---@field op 'deploy'|'recall' Required bay operation.

---The drone flies to an absolute position. The destination need not be charted.
---@class TC.DroneMove
---@field op 'move' Flight operation.
---@field position TC.Position Finite destination within the current surface. No distance limit applies.

---The drone transfers an exact item count. Take moves items to the drone. Put moves items to the target.
---Take from an output or put into an input. Use a cargo store for either direction.
---Fuel accepts compatible fuel. The modules store accepts only compatible modules.
---The station uses matching stacks in slot order and preserves stack data.
---@class TC.DroneItemTransfer
---@field op 'take'|'put' Transfer direction.
---@field target TC.DroneTarget Local store or machine.
---@field store TC.DroneStore Exact target store.
---@field item TC.DroneItem Required item and optional quality.
---@field count integer Positive whole number of items, not stacks.

---A deployed drone puts one item on the ground within reach.
---If the position is blocked, the item stays in the drone.
---@class TC.DroneDrop
---@field op 'drop' Ground transfer.
---@field item TC.DroneItem Cargo item and optional quality.
---@field position TC.Position Ground position on the station surface.

---The drone transfers an exact amount without mixing different fluids.
---Load moves fluid to the drone. Unload moves fluid from the drone.
---Use a compatible port. A change to a recipe can invalidate a port.
---@class TC.DroneFluidTransfer
---@field op 'loadFluid'|'unloadFluid' Transfer direction.
---@field target TC.DroneTarget Station, dock, storage tank or compatible machine.
---@field port integer Positive storage index from the target inspection.
---@field name string Required fluid prototype name.
---@field amount number Positive finite quantity in fluid units.

---The drone mines a finite solid deposit. An integer specifies base cycles, not bonus products.
---The first stop condition ends mining. A condition other than the requested one fails the order.
---The drone must have the required fluid and space for all products of each cycle.
---Base speed is 0.25. Active mining uses 90 kW from the station.
---Force mining productivity gives extra products without extra depletion or fluid use.
---@class TC.DroneMine
---@field op 'mine' Sustained extraction operation.
---@field target TC.DroneTarget Specific resource within reach.
---@field until_condition integer|'full'|'depleted' Positive cycle count, insufficient product space or deposit exhaustion.

---The drone places one real building. The command does not create or fulfill a ghost.
---@class TC.DronePlace
---@field op 'place' Construction operation.
---@field item TC.DroneItem Carried placement item and optional quality.
---@field position TC.Position Legal building center within reach.
---@field direction 'north'|'east'|'south'|'west' Requested cardinal orientation.

---Remove a mineable tree, rock or permitted building. All recoverable products and contents must fit.
---@class TC.DroneRemove
---@field op 'remove' Removal operation, not sustained mining.
---@field target TC.DroneTarget Current local entity.

---The drone selects an unlocked recipe on a compatible machine. A missing recipe clears the selection.
---Do not supply quality without a recipe. A locked recipe or unsafe change prevents the operation.
---@class TC.DroneConfigure
---@field op 'setRecipe' Recipe operation. This does not change circuit settings.
---@field target TC.DroneTarget Current local machine.
---@field recipe? string Exact recipe name. Omit to clear the recipe.
---@field quality? string Installed recipe quality. The default for selection is normal.

---The op field selects exactly one command shape. Other fields are not permitted.
---@alias TC.DroneCommand TC.DroneBayCommand|TC.DroneMove|TC.DroneItemTransfer|TC.DroneDrop|TC.DroneFluidTransfer|TC.DroneMine|TC.DronePlace|TC.DroneRemove|TC.DroneConfigure

---One result describes a whole order. Earlier completed operations stay committed after failure or cancellation.
---The index identifies the last command on success or the interrupted command otherwise.
---The cycles field counts only completed base cycles of the indexed mining command.
---@class TC.DroneResult
---@field drone TC.DroneId Drone that held the order, including a destroyed drone.
---@field ticket TC.DroneTicket Exact order ID.
---@field status 'completed'|'failed'|'cancelled'|'destroyed' Final outcome.
---@field index integer One-based command index.
---@field completed_tick TC.Tick Tick of the terminal outcome.
---@field cycles? integer Completed base cycles for mining, including zero.
---@field reason? 'full'|'depleted'|'missing_fluid'|'missing_stock'|'invalid_target'|'out_of_reach'|'blocked'|'incompatible'|'interrupted'|'engine' Reason for failure or the requested mining stop condition, when applicable.
---@field placed? TC.DroneTarget Identity of the building if the indexed command completed placement.

---The station reports the physical state separately from the order state.
---A completed order retains its ticket until acknowledgement. Destruction can leave an unread result without a live drone.
---@class TC.DroneState
---@field id TC.DroneId Current registration.
---@field quality string Drone quality.
---@field docked boolean True at the station in the assigned bay.
---@field position TC.Position Current position, or station position while docked.
---@field slots integer Effective cargo capacity in slots, excluding the fluid tank.
---@field tank_capacity number Effective tank capacity in fluid units.
---@field flight_speed number Effective flight speed in tiles per simulation tick.
---@field mining_speed number Effective mining speed before division by the resource mining time.
---@field reach number Maximum local interaction and scan distance in tiles.
---@field cargo TC.DroneStack[] Occupied slots in ascending order, including any retained excess cargo.
---@field fluid? TC.DroneFluid Tank contents. Absent for an empty tank.
---@field state 'idle'|'working'|'waiting_power'|'waiting_terrain'|'result' Current order state.
---@field ticket? TC.DroneTicket Current or unacknowledged order. Absent while idle.
---@field index? integer One-based command index for a current or finished order.
---@field cycles? integer Completed base cycles of the indexed mining command.

---The station retains existing drones if the startup setting decreases.
---@class TC.DroneFleet
---@field station TC.DroneTarget Target ID for cargo exchange with this station.
---@field capacity integer Configured bay count. The default is 10.
---@field drones TC.DroneId[] Registered drones in ID order, including docked drones.
---@field reserved integer Vacant bays with unresolved destruction results.
---@field energy number Energy available for work in joules.

---Find this peripheral with peripheral.find('drone_station', wire). Use dot calls.
---Calls require the current station identity, force, surface and selected physical wire path.
---Programs and Console can call all methods. Only saved programs can register for drone_complete.
---The station accepts calls without electricity. Unpaid physical work waits for power.
---Any authorized computer can control the same fleet. Calls take effect in dispatch order.
---Stop, fault and wire loss do not cancel accepted station orders. Removal of the station cancels them.
---Save and reload preserve pending work and unread results. Recovery Mode prevents new work.
---
---All reads return independent snapshots. Do not retain a snapshot as proof of access.
---Use exact nonempty IDs and prototype names. Positions use world tiles on the station surface.
---A deployed drone observes and interacts within reach. A docked drone can access only its own station for transfers and inspection.
---Local mutations require the same force or an eligible natural target. The drone checks the target again before each effect.
---No command selects another surface. A drone cannot follow an old ID to a replacement.
---
---Invalid shapes, arity or unknown fields cause E_ARGUMENT. Invalid values cause E_RANGE.
---A missing drone or target causes E_NOT_FOUND. An invalid path or scope causes E_UNREACHABLE.
---Incomplete discovery can cause E_NETWORK_PENDING. Unsupported operations cause E_UNSUPPORTED.
---Existing call and work limits apply. Excess size causes E_LIMIT. A busy drone causes E_BUSY.
---An admission failure cannot start part of an order. Later physical failures produce a result instead of a call error.
---@class TC.DroneStation
local Station = {}

---Read the current common limits. Use getFleet and getDrone for physical capacities.
---@return TC.Limits limits Effective common limits.
function Station.getLimits() end

---Read the station identity, bay usage and available energy.
---@return TC.DroneFleet fleet Complete current fleet information.
function Station.getFleet() end

---Read position, effective properties, inventory, tank and command progress.
---@param drone TC.DroneId Registered drone at this station.
---@return TC.DroneState state Current drone information.
function Station.getDrone(drone) end

---Inspect generated terrain around a deployed drone. The scan does not generate chunks.
---The result sorts by distance and then by target ID. An incomplete scan fails without a partial result.
---@param drone TC.DroneId Registered deployed drone.
---@param radius number Finite distance in tiles from zero through the current reach.
---@param filter? TC.DroneFilter Omit or supply nil for all visible targets.
---@return TC.DroneObservation[] entities Matching observations. An empty array means no match.
function Station.scan(drone, radius, filter) end

---Read a local tile without generating terrain. Ungenerated terrain causes E_NOT_FOUND.
---@param drone TC.DroneId Registered deployed drone.
---@param position TC.Position World position within reach.
---@return string name Tile prototype name.
function Station.getTile(drone, position) end

---Read the current local target, fluid ports, available stores and recipe.
---@param drone TC.DroneId Registered drone.
---@param target TC.DroneTarget Target ID from a scan, placement or fleet record.
---@return TC.DroneInspection details Current permitted target details.
function Station.inspect(drone, target) end

---Read one accessible store. Use modules to inspect installed modules.
---@param drone TC.DroneId Registered drone.
---@param target TC.DroneTarget Current local target.
---@param store TC.DroneStore Available item store.
---@return TC.DroneStack[] contents Occupied slots in ascending order. An empty array means an empty store.
function Station.inspectInventory(drone, target, store) end

---Submit one command or a dense, nonempty sequence. The station copies the complete order before acceptance.
---The call returns before physical execution. Each drone executes its commands in order until completion, cancellation or the first failure.
---A current order or an unread result prevents another submission for that drone.
---@param drone TC.DroneId Registered drone.
---@param commands TC.DroneCommand|TC.DroneCommand[] One command or a dense array in execution order.
---@return TC.DroneTicket ticket New station order identity, not a completion record.
function Station.submit(drone, commands) end

---Cancel only this active order. Cancellation preserves all committed effects and creates a result.
---@param ticket TC.DroneTicket Exact order ticket.
---@return boolean cancelled True on cancellation. False for an absent or terminal ticket.
function Station.cancel(ticket) end

---Read terminal results without consuming them. Use this method after a missing event or a restart.
---Results stay available until acknowledgement or station removal. The call does not wait for active orders.
---@param ticket? TC.DroneTicket Omit or supply nil for all pending results. A ticket selects only its result.
---@return TC.DroneResult[] results Results in completion order. An absent, active or acknowledged ticket gives an empty array.
function Station.getResults(ticket) end

---Release one result for all controllers. This permits another order or releases a vacant bay.
---@param ticket TC.DroneTicket Exact terminal ticket.
---@return boolean removed True if this call removed the result. False otherwise.
function Station.acknowledge(ticket) end
