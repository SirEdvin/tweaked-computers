-- Each occupied bay owns one registration. The warehouse inventory is never a bay.
local registry=require('scripts.registry')
local warehouse=require('scripts.drone-warehouse')
local orders=require('scripts.drone-orders')
local M={}
M.reach=8
M.mining_speed=.25
function M.capacity_for(force,quality)
  local level=prototypes.quality[quality].level
  local bonus=math.max(0,math.floor(force.worker_robots_storage_bonus))+level
  return math.min(65535,16+4*bonus),1000+250*bonus
end
function M.speed(force,quality)
  return .25*(1+math.max(0,force.worker_robots_speed_modifier)+.1*prototypes.quality[quality].level)
end
function M.resize(d,slots)
  if #d.cargo==slots then return end
  -- Native resize deletes every trailing stack. Leave occupied excess slots withdrawable.
  for i=slots+1,#d.cargo do if d.cargo[i].valid_for_read then return end end
  d.cargo.resize(slots)
end
function M.capacity() return settings.startup['tc-drones-per-station'].value end
function M.used(rec) return (rec.bays and #rec.bays or 0)+(rec.reserved or 0) end
local function access(rec,actor)
  return rec and rec.kind=='drone_station' and not rec.physical_error and warehouse.intact(rec)
    and actor.valid and actor.force.index==rec.force_index and actor.surface.index==rec.surface_index
    and actor.can_reach_entity(rec.body)
end
local function attach(rec,d)
  d.station=rec.id
  rec.bays=rec.bays or {}
  rec.bays[#rec.bays+1]=d.id
  table.sort(rec.bays)
end
local function detach(rec,d)
  for i,id in ipairs(rec.bays) do
    if id==d.id then table.remove(rec.bays,i); d.station=nil; return end
  end
  error('drone is missing from its station')
end
local function item(d)
  return {name='tc-drone',quality=d.quality,health=d.health,count=1}
end
function M.register(rec,actor,quality)
  if not access(rec,actor) then return 'access' end
  if M.used(rec)>=M.capacity() then return 'full' end
  if not quality or not prototypes.quality[quality] then return 'missing' end
  local inv=actor.get_main_inventory()
  local stack=inv and inv.find_item_stack{name='tc-drone',quality=quality}
  if not stack then return 'missing' end
  local id='d-'..string.format('%d',registry.sequence())
  local slots=M.capacity_for(actor.force,quality)
  local d={id=id,quality=stack.quality.name,health=stack.health,cargo=game.create_inventory(slots)}
  stack.count=stack.count-1
  registry.get().fleet.drones[id]=d
  attach(rec,d)
  return nil,d
end
function M.retrieve(rec,actor,id)
  if not access(rec,actor) then return 'access' end
  local drones=registry.get().fleet.drones
  local d=drones[id]
  if not d or d.station~=rec.id then return 'changed' end
  if d.ticket then return 'busy' end
  if d.entity then return 'deployed' end
  if d.fluid or not d.cargo.is_empty() then return 'loaded' end
  local inv=actor.get_main_inventory()
  if not inv or inv.insert(item(d))~=1 then return 'space' end
  detach(rec,d); drones[id]=nil; d.cargo.destroy()
end
function M.deploy(rec,d)
  if d.station~=rec.id or d.entity or not warehouse.intact(rec) then return false end
  local body=rec.body
  local unit=body.surface.create_entity{name='tc-drone',force=body.force,position=body.position,quality=d.quality}
  if not unit then return false end
  unit.health=unit.health*d.health
  unit.speed=M.speed(unit.force,d.quality)
  unit.disabled_by_script=true
  d.entity=unit; d.registration=script.register_on_object_destroyed(unit)
  registry.get().fleet.units[unit.unit_number]=d
  return true
end
function M.dock(d)
  local unit=d.entity
  local number,health=unit.unit_number,unit.get_health_ratio()
  if not unit.destroy() then return false end
  registry.get().fleet.units[number]=nil
  d.entity=nil; d.registration=nil; d.health=health
  return true
end
function M.selected(actor,unit)
  if not unit or not unit.valid or unit.name~='tc-drone' or unit.surface~=actor.surface
    or unit.force~=actor.force or not actor.can_reach_entity(unit) then return end
  local d=registry.get().fleet.units[unit.unit_number]
  if d and d.entity==unit and not d.station then return d.id end
end
function M.adopt(rec,actor,id)
  if not access(rec,actor) then return 'access' end
  if M.used(rec)>=M.capacity() then return 'full' end
  local fleet=registry.get().fleet
  local d=fleet.drones[id]; local unit=d and d.entity
  if not unit or not unit.valid or d.station or d.ticket or fleet.units[unit.unit_number]~=d
    or unit.force_index~=rec.force_index or unit.surface_index~=rec.surface_index then return 'changed' end
  attach(rec,d)
end
local function discard(d,surface,position)
  if d.fluid or not surface and not d.cargo.is_empty() then
    local fluid=d.fluid and prototypes.fluid[d.fluid.name]
    local lost={'tc-warehouse.loss',d.id,surface and 0 or d.cargo.get_item_count(),
      d.fluid and d.fluid.amount or 0,fluid and fluid.localised_name or d.fluid and d.fluid.name or ''}
    log(lost)
    if d.entity and d.entity.valid then d.entity.force.print(lost) end
  end
  if surface then warehouse.spill_inventory(d.cargo,surface,position) end
  d.cargo.destroy(); registry.get().fleet.drones[d.id]=nil
end
function M.lost(unit,registration)
  local fleet=registry.get().fleet
  local d=fleet and fleet.units[unit]
  if not d or registration and registration~=d.registration then return end
  local entity=d.entity
  if d.station then
    local rec=registry.record(d.station)
    if d.ticket then
      orders.finish(rec,d,rec.orders[d.ticket],'destroyed')
      rec.reserved=(rec.reserved or 0)+1
    end
    detach(rec,d)
  end
  fleet.units[unit]=nil
  if entity.valid then discard(d,entity.surface,entity.position) else discard(d) end
end
function M.remove_station(rec,reason)
  local fleet=registry.get().fleet
  local surface=reason~='surface_deleted' and game.get_surface(rec.surface_index)
  for _,id in ipairs(rec.bays or {}) do
    local d=fleet.drones[id]
    if d.ticket then orders.stop(rec,d,rec.orders[d.ticket]); d.ticket=nil end
    if d.entity then
      d.station=nil
      if d.entity.valid then
        d.entity.commandable.set_command{type=defines.command.stop,distraction=defines.distraction.none}
        d.entity.disabled_by_script=true
      end
    else
      if surface then warehouse.spill_stack(item(d),surface,rec.position) end
      discard(d,surface,rec.position)
    end
  end
  rec.bays=nil; rec.orders=nil; rec.results=nil; rec.reserved=nil
end
return M
