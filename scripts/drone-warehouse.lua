-- Containers keep the native inventory. Only the tank and power buffer are private.
local defs=require('scripts.device-definitions')
local registry=require('scripts.registry')
local M={}
function M.light(rec)
  local buffer=rec.children.buffer
  if rec.physical_error or not buffer or not buffer.valid then return 'fault' end
  return buffer.energy>0 and not rec.power_head and 'charged' or 'empty'
end
function M.passive(body)
  -- Inserters and pipes can change contents between ticks. Only unlock during pickup.
  body.minable_flag=false
  if body.name=='tc-drone-station' then
    local cb=body.get_or_create_control_behavior()
    cb.read_contents=false; cb.read_empty_slots=false
    for _,color in ipairs({'red','green'}) do
      assert(body.get_wire_connector(defines.wire_connector_id['circuit_'..color],true))
    end
  end
end
function M.intact(rec)
  local b=rec.body
  if not b.valid or registry.by_entity(b)~=rec or b.direction~=rec.direction
    or b.force_index~=rec.force_index or b.surface_index~=rec.surface_index then return false end
  local p=b.position
  if p.x~=rec.position.x or p.y~=rec.position.y then return false end
  for _,role in ipairs(defs.devices[rec.kind].helpers) do
    local h=rec.children[role]
    local owner,binding=registry.by_entity(h)
    if owner~=rec or binding~=role or h.name~='tc-drone-'..role or h.force_index~=rec.force_index
      or h.surface_index~=rec.surface_index or h.position.x~=p.x or h.position.y~=p.y
      or role=='tank' and h.direction~=rec.direction then return false end
  end
  return true
end
function M.rotate(rec,previous)
  local b,tank=rec.body,rec.children.tank
  if not tank or not tank.valid or registry.by_entity(tank)~=rec or tank.surface_index~=b.surface_index
    or tank.position.x~=b.position.x or tank.position.y~=b.position.y then
    b.direction=previous; return false
  end
  tank.direction=b.direction
  if tank.direction~=b.direction then b.direction=previous; tank.direction=previous; return false end
  rec.direction=b.direction
  return true
end
function M.spill_stack(stack,surface,position)
  surface.spill_item_stack{position=position,stack=stack,drop_full_stack=true,allow_belts=false,enable_looted=true}
end
function M.spill_inventory(inventory,surface,position)
  for i=1,#inventory do
    local stack=inventory[i]
    if stack.valid_for_read then
      M.spill_stack(stack,surface,position)
      stack.clear()
    end
  end
end
return M
