local bays=require('scripts.drone-bays')
local targets=require('scripts.drone-targets')
local defs=require('scripts.device-definitions')
local M={}

function M.place(rec,d,c,spend)
  local unit,pos=d.entity,c.position
  if not unit or not targets.in_reach(unit.position,pos) then return 'out_of_reach' end
  local surface=unit.surface
  if d.blocked or not targets.generated(surface,pos) then return 'blocked' end
  local item=prototypes.item[c.item.name]
  local proto=item and item.place_result
  if not proto or item.type~='item' or not targets.building(proto.type) or defs.by_name[proto.name]
    or proto.hidden or not proto.selectable_in_game or not proto.has_flag('player-creation')
    or not targets.permitted(surface,proto) then return 'incompatible' end
  local single=false
  for _,v in ipairs(proto.items_to_place_this or {}) do
    if v.name==item.name and v.count==1 then single=true end
  end
  if not single or not proto.supports_direction and c.direction~='north' then return 'incompatible' end
  local width,height=proto.tile_width,proto.tile_height
  if c.direction=='east' or c.direction=='west' then width,height=height,width end
  if (pos.x-width/2)%1~=0 or (pos.y-height/2)%1~=0 then return 'blocked' end
  spend(4*#d.cargo+width*height)
  local quality=c.item.quality or 'normal'
  local stack=d.cargo.find_item_stack{name=item.name,quality=quality}
  if not stack then return 'missing_stock' end
  local direction=defines.direction[c.direction]
  local area={{pos.x-width/2+.01,pos.y-height/2+.01},{pos.x+width/2-.01,pos.y+height/2-.01}}
  -- Native build checks can permit replacement. Never overwrite an occupied footprint.
  if surface.count_entities_filtered{area=area,type='entity-ghost',limit=1}>0
    or surface.count_entities_filtered{area=area,collision_mask=proto.collision_mask.layers,limit=1}>0
    or not surface.can_place_entity{name=proto.name,position=pos,direction=direction,force=unit.force,
      build_check_type=defines.build_check_type.manual} then return 'blocked' end
  local e=surface.create_entity{name=proto.name,position=pos,direction=direction,force=unit.force,quality=quality,
    preserve_ghosts_and_corpses=true,move_stuck_players=false,create_build_effect_smoke=false}
  if not e then return 'engine' end
  if e.position.x~=pos.x or e.position.y~=pos.y or e.direction~=direction or not e.operable then
    e.destroy(); return 'incompatible'
  end
  if e.health then e.health=e.health*stack.health end
  stack.count=stack.count-1
  return nil,e
end

local function busy(e)
  local t=e.type
  if (t=='assembling-machine' or t=='furnace') and (e.is_crafting() or e.crafting_progress>0 or e.bonus_progress>0) then return true end
  if t=='inserter' and e.held_stack.valid_for_read then return true end
  if t=='transport-belt' then
    for i=1,e.get_max_transport_line_index() do if #e.get_transport_line(i)>0 then return true end end
  end
  return e.get_fluid_count()>0 or e.burner and e.burner.remaining_burning_fuel>0
end

function M.remove(rec,d,c,spend)
  local e,why=targets.resolve(rec,d,c.target,spend)
  if not e then return why end
  if d.blocked or e.type=='resource' or defs.by_name[e.name] or not e.minable or not e.destructible or busy(e) then return 'blocked' end
  local props=e.prototype.mineable_properties
  if not props.products or props.required_fluid then return 'incompatible' end
  -- Native mining can spill the final product even when forced mining is off.
  local needed=0
  for _,p in ipairs(props.products) do
    if p.type~='item' or not (p.amount or p.amount_max) then return 'incompatible' end
    local max=(p.amount or p.amount_max)+(p.extra_count_fraction and 1 or 0)
    needed=needed+math.ceil(max/prototypes.item[p.name].stack_size)
  end
  for i=1,e.get_max_inventory_index() do
    local inv=e.get_inventory(i)
    if inv then spend(4*#inv); needed=needed+#inv-inv.count_empty_stacks(true,true) end
  end
  local slots=bays.capacity_for(rec.body.force,d.quality)
  spend(4*(slots+#d.cargo))
  bays.resize(d,slots)
  if #d.cargo>slots or d.cargo.count_empty_stacks()<needed then return 'full' end
  if not e.mine{inventory=d.cargo,force=false,raise_destroyed=true} then return 'engine' end
end
return M
