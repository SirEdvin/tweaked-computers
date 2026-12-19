-- Resolve capabilities from the live entity, never from an earlier observation.
local registry=require('scripts.registry')
local warehouse=require('scripts.drone-warehouse')
local bays=require('scripts.drone-bays')
local M={}
local function distance(a,b) return (a.x-b.x)^2+(a.y-b.y)^2 end
function M.in_reach(p,q) return distance(p,q)<=bays.reach^2 end
local function generated(surface,p)
  return surface.is_chunk_generated({math.floor(p.x/32),math.floor(p.y/32)})
end
M.generated=generated
local function chest(t) return t=='container' or t=='logistic-container' end
local function crafter(t) return t=='assembling-machine' or t=='furnace' end
function M.building(t)
  return chest(t) or crafter(t) or t=='storage-tank' or t=='mining-drill' or t=='beacon' or t=='lab'
    or t=='boiler' or t=='inserter' or t=='transport-belt' or t=='electric-pole' or t=='pipe'
end
local function visible(rec,e)
  local t=e.type
  if e.prototype.hidden or not e.prototype.selectable_in_game then return false end
  if t=='resource' or t=='tree' or t=='simple-entity' and e.prototype.count_as_rock_for_filtered_deconstruction then
    return e.force==game.forces.neutral
  end
  return e.force_index==rec.force_index and e.operable and M.building(t)
end
function M.id(e)
  if e.name=='tc-drone-station' or e.name=='tc-drone-dock' then
    local r=registry.by_entity(e)
    if r and not r.physical_error and warehouse.intact(r) then return r.id end
  elseif e.unit_number then return 'u-'..string.format('%d',e.unit_number)
  else
    -- Resources have no unit number. A position narrows the lookup, never authorizes it.
    local p=e.position
    return string.format('n-%d:%d:%d',script.register_on_object_destroyed(e),p.x*256,p.y*256)
  end
end
local function observe(e,id,p)
  return {target=id,position=p,name=e.name,type=e.type,quality=e.quality.name,remaining=e.type=='resource' and e.amount or nil}
end
function M.scan(rec,unit,radius,filter,spend)
  local p,surface=unit.position,unit.surface
  local items={}
  local found=surface.find_entities_filtered{position=p,radius=radius,name=filter.name,type=filter.type}
  spend(32+#found*32)
  for _,e in ipairs(found) do
    local q=e.position
    if distance(p,q)<=radius^2 and generated(surface,q) and visible(rec,e) then
      local id=M.id(e)
      if id then items[#items+1]=observe(e,id,q) end
    end
  end
  table.sort(items,function(a,b)
    spend(2)
    local x,y=distance(a.position,p),distance(b.position,p)
    return x<y or x==y and a.target<b.target
  end)
  return items
end
function M.resolve(rec,d,id,spend)
  local unit=d.entity
  if not unit then
    if id==rec.id then return rec.body end
    return nil,'out_of_reach'
  end
  local p,surface=unit.position,unit.surface
  if id:sub(1,3)=='tc-' then
    local r=registry.record(id)
    if not r or r.surface_index~=rec.surface_index or r.force_index~=rec.force_index
      or r.kind~='drone_dock' and r.kind~='drone_station' or r.physical_error or not warehouse.intact(r) then
      return nil,'invalid_target'
    end
    if not M.in_reach(p,r.position) then return nil,'out_of_reach' end
    return r.body
  end
  local pos,radius=p,bays.reach
  if id:sub(1,2)=='n-' then
    local x,y=id:match('^n%-%d+:(%-?%d+):(%-?%d+)$')
    if not x then return nil,'invalid_target' end
    pos={x=tonumber(x)/256,y=tonumber(y)/256}; radius=0
    if not M.in_reach(p,pos) then return nil,'out_of_reach' end
    if not generated(surface,pos) then return nil,'invalid_target' end
  end
  local found=surface.find_entities_filtered{position=pos,radius=radius}
  spend(32+#found*8)
  for _,e in ipairs(found) do
    if (e.unit_number~=nil)==(radius~=0) and visible(rec,e) and M.in_reach(p,e.position) and M.id(e)==id then return e end
  end
  return nil,'invalid_target'
end
function M.inventory(e,store)
  local t=e.type
  if store=='cargo' and chest(t) then return e.get_inventory(defines.inventory.chest) end
  if store=='input' and crafter(t) then return e.get_inventory(defines.inventory.crafter_input) end
  if store=='output' and crafter(t) then return e.get_output_inventory() end
  if store=='fuel' then return e.get_fuel_inventory() end
  if store=='modules' then return e.get_module_inventory() end
end
function M.stacks(inv,spend)
  spend(#inv*4)
  local items={}
  for i=1,#inv do
    local s=inv[i]
    if s.valid_for_read then items[#items+1]={slot=i,name=s.name,count=s.count,quality=s.quality.name} end
  end
  return items
end
function M.tank(e)
  if chest(e.type) then
    local r=registry.by_entity(e)
    return r and r.children.tank
  end
  if e.type=='storage-tank' or crafter(e.type) or e.type=='mining-drill' then return e end
end
function M.port(tank,i)
  if not tank or i>tank.fluids_count then return end
  local box=tank.get_fluid_box_prototype(i)
  if not box then return end
  local direction=box.production_type or box[1].production_type
  if direction=='none' and tank.type~='storage-tank' then return end
  local filter=tank.get_fluid_filter(i) or box.filter
  if not filter and tank.has_fluid_segment(i) then filter=tank.get_fluid_segment_filter(i) end
  return {index=i,capacity=tank.get_fluid_capacity(i),direction=(direction=='input' or direction=='output') and direction or 'both',
    filter=filter and filter.name,fluid=tank.get_fluid(i)}
end
local stores={'cargo','fuel','input','modules','output'}
local function configurable(e)
  if e.type~='assembling-machine' or e.recipe_locked or e.prototype.fixed_recipe or e.is_crafting()
    or e.crafting_progress>0 or e.bonus_progress>0 or e.get_fluid_count()>0 then return false end
  local cb=e.get_control_behavior()
  if cb and cb.circuit_set_recipe then return false end
  for i=1,e.get_max_inventory_index() do
    local inv=e.get_inventory(i)
    if inv and not inv.is_empty() then return false end
  end
  return true
end
function M.permitted(surface,proto)
  for _,condition in ipairs(proto.surface_conditions or {}) do
    local value=surface.get_property(condition.property)
    if value<condition.min or value>condition.max then return false end
  end
  return true
end
function M.configure(e,c)
  if not configurable(e) then return 'blocked' end
  local quality=c.quality or 'normal'
  if c.recipe then
    local recipe=e.force.recipes[c.recipe]
    local proto=prototypes.recipe[c.recipe]
    if not recipe or not recipe.enabled or recipe.hidden or not e.force.is_quality_unlocked(quality)
      or quality~='normal' and not proto.can_set_quality then return 'incompatible' end
    local categories=e.prototype.crafting_categories
    local supported=false
    for _,category in ipairs(recipe.categories) do if categories[category] then supported=true; break end end
    if not supported or not M.permitted(e.surface,proto) then return 'incompatible' end
  end
  local old,grade=e.get_recipe()
  local ok,removed=pcall(e.set_recipe,c.recipe,c.recipe and quality)
  local selected,q=e.get_recipe()
  if not ok or (selected and selected.name)~=c.recipe or selected and q.name~=quality then
    if selected~=old or q~=grade then e.set_recipe(old,grade) end
    return 'incompatible'
  end
  assert(not next(removed),'empty machine returned unexpected items')
end
function M.inspect(e,id,spend)
  local result=observe(e,id,e.position)
  result.stores={}; result.ports={}; result.crafting=false; result.can_set_recipe=false
  for _,name in ipairs(stores) do
    local inv=M.inventory(e,name)
    if inv and #inv>0 then result.stores[#result.stores+1]=name end
  end
  local tank=M.tank(e)
  if tank then
    spend(tank.fluids_count*32)
    for i=1,tank.fluids_count do result.ports[#result.ports+1]=M.port(tank,i) end
  end
  if crafter(e.type) then
    local recipe,quality=e.get_recipe()
    if recipe then result.recipe={name=recipe.name,quality=quality.name} end
    result.crafting=e.is_crafting()
    result.can_set_recipe=configurable(e)
  end
  return result
end
return M
