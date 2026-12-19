-- Physical ownership only. No guest objects, runtime functions or callbacks stored.
local defs=require('scripts.device-definitions')
local registry=require('scripts.registry')
local runtime=require('scripts.runtime.computer')
local scheduler=require('scripts.scheduler')
local limits=require('scripts.runtime.limits')
local errors=require('scripts.runtime.errors')
local radar=require('scripts.radar')
local speaker=require('scripts.speaker')
local warehouse=require('scripts.drone-warehouse')
local bays=require('scripts.drone-bays')
local M={}
local RED,GREEN=defines.wire_connector_id.circuit_red,defines.wire_connector_id.circuit_green
local checked_port -- Defined with connector(); shared by available().
local function physical_supported(rec)
  return rec and rec.schema_version==1 and rec.physical_version==1
    and (rec.native_carrier=='speaker' or rec.native_carrier=='radar'
      or defs.devices[rec.kind] and rec.layout_version==2 and rec.availability_version==1)
end
function M.request_observation(rec,tick)
  if not physical_supported(rec) or rec.kind=='radar' or rec.physical_error and rec.body.valid or registry.record(rec.id)~=rec then return end
  local clock=registry.maintenance_clock('physical'); local position=clock.deadline_positions[rec.id]
  local prior=position and clock.deadlines[position]
  registry.maintenance_set('physical',rec.id,rec,prior and math.min(tick,prior.tick) or tick)
end
-- Material transport is family-specific; computers own data on their entity.
local item_adapters={}
local initialize_computer
function M.register_computer_initializer(fn)
  assert(not initialize_computer and type(fn)=='function'); initialize_computer=fn
end
local blueprint_adapter,undo_adapter
function M.register_undo_adapter(adapter)
  assert(not undo_adapter); undo_adapter=adapter
end
function M.register_blueprint_adapter(adapter)
  assert(not blueprint_adapter and type(adapter.after_build)=='function' and type(adapter.on_ghost)=='function')
  blueprint_adapter=adapter
end
function M.register_item_adapter(kind,adapter)
  assert((kind=='kv' or kind=='monitor' or kind=='dashboard') and not item_adapters[kind])
  assert(type(adapter.initialize)=='function' and type(adapter.snapshot)=='function'
    and type(adapter.restore)=='function' and type(adapter.tag)=='string')
  item_adapters[kind]=adapter
end
local function position(rec,index,direction)
  local x,y=defs.offset(rec.kind,index,direction)
  return {x=rec.body.position.x+x,y=rec.body.position.y+y}
end
local function protect(port)
  port.minable_flag=false; port.destructible=false; port.operable=false; port.rotatable=false
end
local function create_port(body,role,pos,direction,token)
  local pad=defs.pad_name(defs.by_name[body.name],role)
  local port
  if token then
    for _,ghost in ipairs(body.surface.find_entities_filtered{area={{pos.x-0.25,pos.y-0.25},{pos.x+0.25,pos.y+0.25}},type='entity-ghost',force=body.force}) do
      local tag=ghost.tags and ghost.tags.tc_port
      if ghost.ghost_name==pad and type(tag)=='table' and tag.version==1 and tag.token==token
        and tag.role==role and tag.body==body.name and ghost.position.x==pos.x and ghost.position.y==pos.y then
        -- create_entity at the same spot would delete this ghost and its wires.
        local _; _,port=ghost.revive{raise_revive=false}; if port then break end
      end
    end
  end
  port=port or body.surface.create_entity{name=pad,position=pos,direction=direction,
    force=body.force,quality=body.quality,create_build_effect_smoke=false}
  if not port then errors.raise('E_ENGINE','could not create owned '..role..' port') end
  local ok,e=pcall(function()
    protect(port)
    local behavior=port.get_or_create_control_behavior()
    -- Passive endpoints have no section at all and are disabled permanently.
    for i=behavior.sections_count,1,-1 do behavior.remove_section(i) end
    behavior.enabled=false
    assert(port.get_wire_connector(defines.wire_connector_id.circuit_red,true),'red endpoint missing')
    assert(port.get_wire_connector(defines.wire_connector_id.circuit_green,true),'green endpoint missing')
  end)
  if not ok then port.destroy(); error(e,0) end
  return port
end
function M.endpoint(rec,role)
  if role=='network' and rec.kind~='drone_dock' then return rec.body end
  return rec.children[role]
end
function M.available(rec)
  if not registry.supported(registry.get()) or not rec or not rec.body or not rec.body.valid then return false end
  if rec.native_carrier=='radar' then return radar.available(rec) end
  if rec.native_carrier=='speaker' then return speaker.available(rec) end
  if not defs.devices[rec.kind] or rec.layout_version~=2 or rec.availability_version~=1 then return false end
  if rec.physical_version~=1 or rec.physical_error then return false end
  if rec.kind=='drone_dock' then return warehouse.intact(rec) end
  -- One placement proof per role, then both color connectors (as connector() twice).
  for _,role in ipairs(defs.devices[rec.kind].roles) do
    local port=checked_port(rec,role)
    if not port or not port.get_wire_connector(RED,false) or not port.get_wire_connector(GREEN,false) then return false end
  end
  return true
end
-- Host compatibility name; custom availability is exclusively physical.
M.has_power=M.available
require('scripts.runtime.principal').register_availability(M.available)
local function passive(body)
  if body.type=='container' then return warehouse.passive(body) end
  body.operable=defs.by_name[body.name]~='computer'
  local cb=body.get_or_create_control_behavior(); cb.enabled=false
  for i=cb.sections_count,1,-1 do cb.remove_section(i) end
  for _,color in ipairs({'red','green'}) do
    assert(body.get_wire_connector(defines.wire_connector_id['circuit_'..color],true),'shell connector missing')
  end
end
function M.reset_network(rec)
  if rec.layout_version==2 and rec.body.valid then
    local owner,role=registry.by_entity(rec.body)
    if owner==rec and role=='body' then passive(rec.body) end
  end
end

function M.clear_output(rec)
  local port=rec.children.output
  if port and port.valid then
    local owner,role=registry.by_entity(port)
    if owner==rec and role=='output' then
      local cb=port.get_or_create_control_behavior()
      cb.enabled=false
      for i=cb.sections_count,1,-1 do cb.remove_section(i) end
    end
  end
  rec.output_bank=nil; rec.output_owner=nil
  registry.output_changed(rec)
end

function M.build(body,token)
  if speaker.supports(body) then return speaker.build(body) end
  if radar.supports(body) then return radar.build(body) end
  if not body or not body.valid or not defs.by_name[body.name] then return nil end
  local existing=registry.by_entity(body)
  if existing then return existing end -- duplicate raised build is idempotent
  local kind=defs.by_name[body.name]
  if kind=='monitor' then
    local n=0; for _,rec in pairs(registry.get().devices) do if rec.kind=='monitor' then n=n+1 end end
    if n>=256 then return nil,errors.new('E_CAPACITY','monitor tile capacity reached') end
  end
  if not defs.cardinal(body.direction) then return nil,errors.new('E_ARGUMENT','cardinal device direction required') end
  local staged={}; local rec
  local ok,e=pcall(function()
    -- Allocate every physical part before publishing the new registry identity.
    for index,role in ipairs(defs.devices[kind].roles) do
      if role~='network' then
        local x,y=defs.offset(kind,index,body.direction)
        local port=create_port(body,role,{x=body.position.x+x,y=body.position.y+y},body.direction,token)
        staged[#staged+1]={role=role,entity=port}
      end
    end
    for _,role in ipairs(defs.devices[kind].helpers or {}) do
      local helper=assert(body.surface.create_entity{name='tc-drone-'..role,force=body.force,
        position=body.position,direction=body.direction,create_build_effect_smoke=false},'drone storage allocation failed')
      staged[#staged+1]={role=role,entity=helper}
      protect(helper)
    end
    passive(body)
    rec=registry.register(kind,body)
    for _,child in ipairs(staged) do registry.bind_child(rec.id,child.role,child.entity) end
    rec.physical_version=1; rec.layout_version=2; rec.direction=body.direction
    rec.position={x=body.position.x,y=body.position.y}
    rec.availability_version=1; rec.powered=M.available(rec)
    if defs.devices[kind].helpers then assert(rec.powered,'incomplete drone warehouse') end
    if kind=='computer' and initialize_computer then initialize_computer(rec)
    elseif item_adapters[kind] then item_adapters[kind].initialize(rec)
    elseif kind=='computer' or kind=='kv' then
      body.minable_flag=false; rec.mining_guard='awaiting-data-bearing-snapshots'
    end
  end)
  if ok then registry.art_changed(rec); return rec end
  if rec and not registry.remove(rec.id,'placement_rollback') then
    rec.physical_error='placement cleanup failed; retained for recovery'
    -- Bind any unbound staged parts so none can become an untracked orphan.
    for _,child in ipairs(staged) do
      if not rec.children[child.role] then registry.bind_child(rec.id,child.role,child.entity) end
    end
    return nil,errors.new('E_ENGINE',rec.physical_error),true
  end
  for _,child in ipairs(staged) do if child.entity.valid then child.entity.destroy() end end
  return nil,type(e)=='table' and e or errors.new('E_ENGINE',tostring(e):sub(1,256))
end
function M.remove(id,reason,destroy_body)
  local rec=registry.record(id)
  if not rec or not rec.physical_version then return false end
  if not registry.remove(id,reason) then return false end
  if rec.kind=='drone_station' then bays.remove_station(rec,reason) end
  -- Exact retained objects only; never find/destroy by position or unit number.
  for _,port in pairs(rec.children) do if port.valid then port.destroy() end end
  if destroy_body and rec.body.valid then rec.body.destroy() end
  return true
end
function M.pickup_warehouse(rec,player)
  local b=rec.body
  if not defs.devices[rec.kind].helpers or not M.available(rec) or player.force.index~=rec.force_index
    or player.surface.index~=rec.surface_index or not player.can_reach_entity(b) then return 'access' end
  if bays.used(rec)>0 then return 'occupied' end
  if not b.get_inventory(defines.inventory.chest).is_empty() then return 'items' end
  if rec.children.tank.get_fluid(1) then return 'fluid' end
  b.minable_flag=true
  local ok,mined=pcall(player.mine_entity,b,false)
  if b.valid then b.minable_flag=false end
  if not ok then error(mined,0) end
  if not mined or b.valid then return 'refused' end
  -- A character without a player can mine without raising on_player_mined_entity.
  if registry.record(rec.id)==rec then M.remove(rec.id,'entity_removed',false) end
end
function M.connector(rec,role,color)
  if type(rec)=='string' then rec=registry.record(rec) end
  if not rec or rec.physical_version~=1 or rec.physical_error or not rec.body.valid then return nil end
  if rec.native_carrier=='radar' then
    if color~='red' and color~='green' then errors.raise('E_ARGUMENT','red or green connector required') end
    return radar.connector(rec,role,color)
  end
  if rec.native_carrier=='speaker' then
    if color~='red' and color~='green' then errors.raise('E_ARGUMENT','red or green connector required') end
    return speaker.connector(rec,role,color)
  end
  if color~='red' and color~='green' then
    -- Same order as before: a moved body still returns nil before the color check.
    local body=rec.body; local at=body.position
    if body.direction~=rec.direction or at.x~=rec.position.x or at.y~=rec.position.y then return nil end
    errors.raise('E_ARGUMENT','red or green connector required')
  end
  local port=checked_port(rec,role)
  return port and port.get_wire_connector(color=='red' and RED or GREEN,false)
end
-- Live body/port placement, ownership and scope proof shared by both colors.
function checked_port(rec,role)
  if rec.layout_version~=2 then return nil end
  if rec.kind=='drone_station' and not warehouse.intact(rec) then return nil end
  local body=rec.body; local direction=body.direction; local at=body.position
  if direction~=rec.direction or at.x~=rec.position.x or at.y~=rec.position.y then return nil end
  local is_body=role=='network'
  local port=is_body and body or rec.children[role]
  if not port or not is_body and not port.valid then return nil end
  local index
  for i,r in ipairs(defs.devices[rec.kind].roles) do if r==role then index=i; break end end
  if not index then return nil end
  local expected=rec.position
  if not is_body then
    local x,y=defs.offset(rec.kind,index,rec.direction); expected={x=at.x+x,y=at.y+y}
  end
  local port_at=is_body and at or port.position
  if port_at.x~=expected.x or port_at.y~=expected.y or (is_body and direction or port.direction)~=rec.direction then return nil end
  local owner,bound_role=registry.by_entity(port)
  local expected_role=is_body and 'body' or role
  -- Index reads avoid creating LuaForce/LuaSurface wrappers on this hot path.
  if owner~=rec or bound_role~=expected_role or body.force_index~=rec.force_index
    or body.surface_index~=rec.surface_index then return nil end
  if not is_body and (port.force_index~=rec.force_index or port.surface_index~=rec.surface_index) then return nil end
  return port
end
function M.rotate(rec,previous_direction)
  registry.art_changed(rec)
  if rec and rec.native_carrier then return true end
  if not rec or rec.physical_version~=1 or not rec.body.valid then return false end
  local direction=rec.body.direction
  if not defs.cardinal(direction) then rec.body.direction=previous_direction; return false end
  if defs.devices[rec.kind].helpers then return warehouse.rotate(rec,previous_direction) end
  local moved={}
  local ok,e=pcall(function()
    for index,role in ipairs(defs.devices[rec.kind].roles) do
      if role~='network' then
        local port=assert(rec.children[role]); assert(port.valid,'owned port missing')
        moved[#moved+1]={entity=port,position=port.position,direction=port.direction}
        assert(port.teleport(position(rec,index,direction),nil,false,false),'owned port teleport refused')
        port.direction=direction
      end
    end

  end)
  if not ok then
    rec.body.direction=previous_direction
    local restored=true
    for _,old in ipairs(moved) do
      if not old.entity.valid or not old.entity.teleport(old.position,nil,false,false) then restored=false
      else old.entity.direction=old.direction end
    end
    if not restored then
      rec.physical_error='rotation restoration failed; device retained inertly'
      registry.cleanup(rec,rec.run_id,'physical_failure'); rec.powered=false
      if rec.kind=='computer' then runtime.stop(rec.id) end
    end
    return false,e
  end
  rec.direction=direction; rec.position={x=rec.body.position.x,y=rec.body.position.y}
  if rec.kind=='monitor' then rec.monitor_art_dirty=true; registry.monitor_changed(rec,true) end
  return true
end
local function refund(event,body)
  local player=event.player_index and game.get_player(event.player_index)
  local inventory=event.robot and event.robot.valid and event.robot.get_inventory(defines.inventory.robot_cargo)
  local function give(stack)
    if not stack.valid_for_read or stack.name~=defs.devices[defs.by_name[body.name]].name then return false end
    -- A robot stack may contain more than the one item used for this placement.
    -- Clone exactly one, preserving tags/quality/labels without changing its cargo.
    local copy=game.create_inventory(1)
    copy[1].set_stack(stack); copy[1].count=1
    local inserted=player and player.insert(copy[1]) or inventory and inventory.insert(copy[1]) or 0
    if inserted==0 then
      body.surface.spill_item_stack{position=body.position,stack=copy[1],enable_looted=true,force=body.force}
    end
    copy.destroy()
    return true
  end
  if event.consumed_items then
    for i=1,#event.consumed_items do if give(event.consumed_items[i]) then return end end
  elseif event.stack then give(event.stack) end
end
local function consumed(event,body)
  if event.consumed_items then
    for i=1,#event.consumed_items do
      local stack=event.consumed_items[i]
      if stack.valid_for_read and stack.name==defs.devices[defs.by_name[body.name]].name then return stack end
    end
  elseif event.stack and event.stack.valid_for_read and event.stack.name==defs.devices[defs.by_name[body.name]].name then return event.stack end
end
function M.on_built(event)
  local body=event.entity
  if body and body.valid and defs.drone_helpers[body.name] then
    if not registry.by_entity(body) then body.destroy() end
    return
  end
  -- Native bodies acquire identities only from a computer-rooted physical proof.
  if speaker.supports(body) or radar.supports(body) then return end
  if undo_adapter then undo_adapter.on_ghost(event) end
  if blueprint_adapter and blueprint_adapter.on_ghost(event) then return end
  if not body or not body.valid or not defs.by_name[body.name] then return end
  if registry.by_entity(body) then return end -- duplicate build must not replay item data
  local token=event.tags and event.tags.tc_body_token
  if type(token)~='string' or #token>128 then token=nil end
  local prepared,undo_payload=true,nil
  if undo_adapter and defs.by_name[body.name]=='computer' then prepared,undo_payload=pcall(undo_adapter.prepare,event) end
  local rec,e,retained
  if prepared then rec,e,retained=M.build(body,token) else e=undo_payload; undo_payload=nil end
  if rec and undo_payload then
    local ok,err=pcall(undo_adapter.apply,rec,undo_payload)
    if not ok then e=err; retained=not M.remove(rec.id,'undo_restore_refused',false); rec=nil end
  end
  local material_restored=undo_payload~=nil
  if rec and item_adapters[rec.kind] then
    local adapter=item_adapters[rec.kind]; local stack=consumed(event,body)
    -- Only a material item carries data. Blueprint/ghost/script tags must not
    -- duplicate a database, and cloning calls build() without a consumed item.
    local tags=stack and stack.tags
    if tags and tags[adapter.tag]~=nil then
      local ok,err=pcall(adapter.restore,rec,tags[adapter.tag])
      material_restored=ok
      if not ok then
        e=type(err)=='table' and err or errors.new('E_ENGINE','item restore failed')
        retained=not M.remove(rec.id,'item_restore_refused',false); rec=nil
      end
    end
  end
  if rec and blueprint_adapter then
    local ok,err=pcall(blueprint_adapter.after_build,rec,event,material_restored)
    if not ok then
      rec.physical_error='blueprint settings refused; source/item data retained'
      if rec.kind=='computer' then runtime.retire(rec,'faulted','invalid_blueprint') end
      rec.powered=false; e=err
    end
  end
  if not rec then
    if not retained then
      local recovery=undo_adapter and undo_adapter.recovery(event,body)
      if recovery~=false then refund(event,body); body.destroy() end
    elseif undo_payload then body.minable_flag=false end
    log('TC placement refused: '..(e and e.message or 'unknown failure'))
    local player=event.player_index and game.get_player(event.player_index)
    if player then player.print('Placement refused: '..(e and e.message or 'unknown failure')) end
  end
end
function M.on_removed(event)
  if event.entity and event.entity.valid and event.entity.name=='tc-drone' then
    bays.lost(event.entity.unit_number); return
  end
  if undo_adapter then undo_adapter.on_removed(event) end
  local rec,role=registry.by_entity(event.entity)
  if rec and rec.physical_version and role=='body' then
    if not event.buffer and defs.devices[rec.kind] and defs.devices[rec.kind].helpers then
      warehouse.spill_inventory(rec.body.get_inventory(defines.inventory.chest),rec.body.surface,rec.body.position)
    end
    if undo_adapter then undo_adapter.capture(rec,event) end
    local adapter=item_adapters[rec.kind]
    if event.buffer and adapter then
      -- The engine still owns the body and its temporary mining buffer here.
      -- Serialize before unregistering its exact identity/ports. No guest code.
      local snapshot=adapter.snapshot(rec,event.tick or game.tick)
      local target
      for i=1,#event.buffer do
        local stack=event.buffer[i]
        if stack.valid_for_read and stack.name==defs.devices[rec.kind].name then target=stack; break end
      end
      assert(target,'data-bearing mining result missing; database retained')
      local tags=target.tags or {}; tags[adapter.tag]=snapshot; target.tags=tags
    end
    M.remove(rec.id,'entity_removed',false)
  end
end
function M.on_cloned(event)
  local body=event.destination
  if not body or not body.valid then return end
  if defs.drone_helpers[body.name] or body.name=='tc-drone' then body.destroy(); return end
  if speaker.supports(body) or radar.supports(body) then return end
  if defs.by_name[body.name] then
    local source,role=registry.by_entity(event.source)
    local warehouse_clone=defs.devices[defs.by_name[body.name]].helpers
    if warehouse_clone then body.get_inventory(defines.inventory.chest).clear() end
    local rec,_,retained=M.build(body)
    if warehouse_clone and not rec and not retained then body.destroy() end
    if rec and source and role=='body' and blueprint_adapter then blueprint_adapter.clone(rec,source) end
  elseif defs.port_role(body.name) and blueprint_adapter then
    blueprint_adapter.clone_port(event)
  end
end
function M.on_surface_removed(event)
  local root=registry.get(); if not registry.supported(root) then return end
  local ids={}; for _,id in ipairs(root.order) do ids[#ids+1]=id end
  for id,rec in pairs(root.devices) do if rec.kind=='radar' then ids[#ids+1]=id end end
  table.sort(ids)
  for _,id in ipairs(ids) do local rec=registry.record(id)
    if rec and rec.surface_index==event.surface_index then M.remove(id,'surface_deleted',false) end
  end
end
function M.on_forces_merging(event)
  local root=registry.get(); if not registry.supported(root) then return end
  for _,id in ipairs(root.order) do local rec=registry.record(id)
    if rec and (rec.force_index==event.source.index or rec.force_index==event.destination.index) then
      if rec.kind=='computer' then runtime.retire(rec,'stopped','force_merge') else registry.cleanup(rec,rec.run_id,'force_merge'); M.clear_output(rec) end
      M.request_observation(rec,game.tick+1)
    end
  end
  for _,rec in pairs(root.devices) do
    if rec.kind=='radar' and (rec.force_index==event.source.index or rec.force_index==event.destination.index) then
      registry.cleanup(rec,rec.run_id,'force_merge'); M.clear_output(rec)
    end
  end
end
function M.on_object_destroyed(event)
  local root=registry.get(); if not registry.supported(root) then return end
  if event.type==defines.target_type.entity and root.fleet and root.fleet.units[event.useful_id] then
    bays.lost(event.useful_id,event.registration_number); return
  end
  local binding=event.type==defines.target_type.entity and root.entities[event.useful_id]
  if binding and binding.destruction_registration==event.registration_number then
    local rec=registry.record(binding.id)
    local entity=rec and (binding.role=='body' and rec.body or rec.children[binding.role])
    if physical_supported(rec) and rec.generation==binding.generation and entity and not entity.valid then
      if rec.kind=='radar' then M.remove(rec.id,'native_body_lost',false)
      else M.request_observation(rec,event.tick+1) end
    end
    return
  end
  local id=root.radar_destructions[event.registration_number]
  local rec=id and registry.record(id)
  if rec and rec.kind=='radar' and rec.destruction_registration==event.registration_number and not rec.body.valid then
    M.remove(id,'native_body_lost',false)
  end
end
function M.on_rotated(event)
  local rec,role=registry.by_entity(event.entity)
  if rec and role=='body' then M.rotate(rec,event.previous_direction) end
end
function M.unlocks()
  for _,force in pairs(game.forces) do
    local advanced=force.technologies['tc-interplanetary-radar']
    if advanced and advanced.researched and force.recipes['tc-interplanetary-radar'] then force.recipes['tc-interplanetary-radar'].enabled=true end
    local drones=force.technologies['tc-programmable-drones']
    if drones and drones.researched then
      for _,def in ipairs(defs.drone_hardware) do force.recipes[def.name].enabled=true end
    end
    for _,kind in ipairs(defs.order) do
      local def=defs.devices[kind]; local technology=force.technologies[def.technology]
      if technology and technology.researched then force.recipes[def.name].enabled=true end
    end
  end
end
local function observe(rec,tick,spend)
    local id=rec.id
      spend(16)
      if rec.kind~='drone_dock' and (not rec.status_art or not rec.status_art.object.valid
        or rec.kind=='drone_station' and rec.status_art.name~=warehouse.light(rec)) then registry.art_changed(rec,tick) end
      if rec and rec.kind=='logic' then rec.logic_sample=nil; rec.output_bank=nil end
      if rec and rec.native_carrier=='speaker' then
        speaker.reconcile(rec,spend)
      elseif rec and rec.kind=='monitor' and rec.layout_version==2 and not rec.monitor_repair then
        M.observe_monitor(rec,tick)
      elseif rec and rec.physical_version==1 then
        if not rec.body.valid then
          spend(limits.registry_entries*6)
          M.remove(id,'body_lost',false)
        elseif not rec.physical_error then
          if rec.body.force.index~=rec.force_index or rec.body.surface.index~=rec.surface_index then
            spend(16)
            if not registry.cleanup(rec,rec.run_id,'authority_changed') then
              rec.physical_error='authority cleanup failed'; rec.powered=false; registry.art_changed(rec,tick); return
            end
            rec.force_index=rec.body.force.index; rec.surface_index=rec.body.surface.index
            if rec.kind=='computer' then runtime.retire(rec,'stopped','authority_changed') end
            for _,port in pairs(rec.children) do if port.valid then port.force=rec.body.force end end
            M.rotate(rec,rec.direction)
          end
          local def=defs.devices[rec.kind]
          for _,role in ipairs(def.helpers or def.roles) do
            local port=M.endpoint(rec,role)
            if not port or not port.valid then
              rec.physical_error='owned port missing; device retained for recovery'
              registry.cleanup(rec,rec.run_id,'physical_failure'); rec.powered=false
              registry.art_changed(rec,tick)
              if rec.kind=='computer' then runtime.stop(id) end
              return
            end
          end
          local at=rec.body.position
          if rec.body.direction~=rec.direction or at.x~=rec.position.x or at.y~=rec.position.y then
            M.rotate(rec,rec.direction)
          end
          rec.powered=M.available(rec)
          if rec.kind=='monitor' then rec.monitor_repair=nil; registry.monitor_changed(rec,true) end
        end
      end
end
local function observe_due(item,tick,spend)
  local rec=registry.record(item.id)
  if rec~=item.owner or not physical_supported(rec) then return end
  if rec.generation~=item.generation then M.request_observation(rec,tick+1); return end
  observe(rec,tick,spend)
  if registry.record(rec.id)==rec and not rec.physical_error then
    M.request_observation(rec,tick+(rec.monitor_repair and 1 or limits.topology_latency_ticks))
  end
end
function M.reconcile(tick,spend)
  scheduler.drain_clock('physical',tick,spend,nil,observe_due)
end
-- Change detection only: later calls and publication still prove live authority.
function M.observe_monitor(rec,tick)
  local body=rec.body
  local repair=not body or not body.valid
  if not repair then
    local at=body.position
    repair=body.direction~=rec.direction or at.x~=rec.position.x or at.y~=rec.position.y
      or body.force.index~=rec.force_index or body.surface.index~=rec.surface_index
  end
  local available=M.available(rec)
  if repair and not rec.monitor_repair then
    rec.monitor_repair=true; registry.monitor_changed(rec,true)
    M.request_observation(rec,tick+1)
  end
  if rec.monitor_available~=available then
    rec.monitor_available=available; rec.monitor_art_dirty=true; registry.monitor_changed(rec,false)
  end
end
registry.register_initializer('physical-observations',function(root)
  if not registry.supported(root) or not registry.scheduling_supported(root) then return end
  local valid,clock=pcall(registry.maintenance_clock,'physical')
  if not valid then root.scheduling_diagnostic=clock; return end
  for _,id in ipairs(root.order) do
    local rec=registry.record(id)
    if physical_supported(rec) then
      registry.track_physical(rec)
      if (not rec.physical_error or not rec.body.valid) and not clock.deadline_positions[id] then
        M.request_observation(rec,game.tick+1+(rec.body.valid and rec.body.unit_number%limits.topology_latency_ticks or 0))
      end
    end
  end
end)
scheduler.register_phase('lifecycle','00-physical-observation',M.reconcile,
  function(root,tick) return registry.clock_due(root,'physical',tick) end)
return M
