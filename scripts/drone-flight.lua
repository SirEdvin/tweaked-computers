local registry=require('scripts.registry')
local scheduler=require('scripts.scheduler')
local warehouse=require('scripts.drone-warehouse')
local bays=require('scripts.drone-bays')
local orders=require('scripts.drone-orders')
local cargo=require('scripts.drone-cargo')
local mining=require('scripts.drone-mining')
local construction=require('scripts.drone-construction')
local targets=require('scripts.drone-targets')
local M={}
local bay_cost,per_tile,leg_length=10000,20000,32
local function funded(rec,order,cost,tick)
  if (not rec.power_head or rec.power_head==order) and rec.children.buffer.energy>=cost then
    return true
  end
  if order.state~='waiting_power' then
    order.state='waiting_power'; order.prev=rec.power_tail
    if order.prev then order.prev.next=order else rec.power_head=order end
    rec.power_tail=order
  end
  if rec.power_head==order then orders.schedule(order,tick+15) end
  return false
end
local function key(surface,x,y) return surface.index..':'..x..':'..y end
function M.on_generated(event)
  local fleet=registry.get().fleet
  local requests=fleet and fleet.requests
  if not requests or not next(requests) then return end
  local p=event.position
  local group=requests[key(event.surface,p.x,p.y)]
  if group then registry.maintenance_set('drone',group.id,group,event.tick+1) end
end
local function terrain(rec,order,unit,goal,tick)
  local p,surface=unit.position,unit.surface
  local x,y=math.floor(goal.x/32),math.floor(goal.y/32)
  -- A diagonal leg can cross either of the two adjacent chunks.
  for i=math.min(x,math.floor(p.x/32)),math.max(x,math.floor(p.x/32)) do
    for j=math.min(y,math.floor(p.y/32)),math.max(y,math.floor(p.y/32)) do
      if not surface.is_chunk_generated({i,j}) then
        local id=key(surface,i,j)
        local fleet=registry.get().fleet
        fleet.requests=fleet.requests or {}
        local group=fleet.requests[id]
        if not group then
          group={id=id,waiters={},count=0}; fleet.requests[id]=group
          surface.request_to_generate_chunks({i*32+16,j*32+16},0)
        end
        orders.leave_power(rec,order)
        order.state='waiting_terrain'; order.chunk=id
        group.count=group.count+1; group.waiters[order.result.ticket]=order
        orders.schedule(order,tick+3600)
        return false
      end
    end
  end
  return true
end
local function near(a,b) return (a.x-b.x)^2+(a.y-b.y)^2<=.25 end
-- The scheduler can stop while Factorio still moves a unit on its paid leg.
registry.register_initializer('drone-flight',function(root)
  if not registry.recovery then return end
  for _,d in pairs(root.fleet.units) do
    local rec=d.ticket and registry.record(d.station)
    local order=rec and rec.orders[d.ticket]
    if order and order.leg and not order.leg.arrived and d.entity.valid then
      d.entity.disabled_by_script=true
      order.leg.paused=true
      orders.schedule(order,game.tick+1)
    end
  end
end)
function M.on_arrival(event)
  local fleet=registry.get().fleet
  local d=fleet and fleet.units[event.unit_number]
  if not d or not d.ticket or not d.entity.valid then return end
  local rec=registry.record(d.station)
  local order=rec and rec.orders[d.ticket]
  local leg=order and order.leg
  if not leg or leg.arrived or leg.paused or event.tick<=leg.start or leg.unit~=event.unit_number
    or d.entity.unit_number~=leg.unit or order.result.drone~=d.id or order.generation~=rec.generation
    or event.was_distracted or event.result~=defines.behavior_result.success or not near(d.entity.position,leg.goal) then return end
  leg.arrived=true
  d.entity.commandable.set_command{type=defines.command.stop,distraction=defines.distraction.none}
  d.entity.disabled_by_script=true
  orders.schedule(order,event.tick+1)
end
local function fly(rec,order,unit,target,tick)
  local p=unit.position
  local dx,dy=target.x-p.x,target.y-p.y
  local distance=math.sqrt(dx*dx+dy*dy)
  local length=math.min(distance,leg_length)
  local goal={x=p.x+length*dx/distance,y=p.y+length*dy/distance}
  if not terrain(rec,order,unit,goal,tick) then return end
  local cost=math.ceil(length*per_tile)
  if not funded(rec,order,cost,tick) then return end
  orders.leave_power(rec,order)
  local buffer=rec.children.buffer
  buffer.energy=buffer.energy-cost
  unit.speed=bays.speed(unit.force,unit.quality.name)
  unit.disabled_by_script=false
  unit.commandable.set_command{type=defines.command.go_to_location,destination=goal,radius=0,
    distraction=defines.distraction.none,pathfind_flags={cache=false,prefer_straight_paths=true}}
  order.leg={unit=unit.unit_number,start=tick,goal=goal}
  -- A lost native callback must not leave the bay permanently busy.
  orders.schedule(order,tick+600)
end
local function work(item,tick,spend)
  local order=item.owner
  local fleet=registry.get().fleet
  if order.waiters then
    if fleet.requests[item.id]~=order then return end
    -- Keep native generation callbacks constant-time even with a large shared frontier.
    for _=1,16 do
      local id,waiting=next(order.waiters)
      if not id then return end
      spend(256)
      orders.leave_terrain(waiting); orders.schedule(waiting,tick+1)
    end
    if order.count>0 then return 'pending' end
    return
  end
  spend(256)
  local rec=registry.record(order.station)
  local result=order.result
  local d=fleet.drones[result.drone]
  if not rec or not rec.orders or rec.orders[item.id]~=order or not d or d.ticket~=item.id
    or d.station~=rec.id or result.status then return end
  local unit=d.entity
  if unit and not unit.valid then return orders.finish(rec,d,order,'destroyed') end
  if order.generation~=rec.generation or rec.physical_error or not warehouse.intact(rec)
    or unit and (fleet.units[unit.unit_number]~=d or unit.surface_index~=rec.surface_index or unit.force_index~=rec.force_index) then
    return orders.finish(rec,d,order,'failed','interrupted')
  end
  if order.chunk then return orders.finish(rec,d,order,'failed','blocked') end
  if order.leg then
    if order.leg.paused and unit and unit.unit_number==order.leg.unit then
      order.leg.paused=nil
      unit.disabled_by_script=false
      orders.schedule(order,tick+600)
      return
    end
    if not order.leg.arrived or not unit or not near(unit.position,order.leg.goal) then
      return orders.finish(rec,d,order,'failed','interrupted')
    end
    order.leg=nil
  end
  local command=order.commands[result.index]
  local op=command.op
  if op=='deploy' and unit or (op=='move' or op=='recall') and not unit then
    return orders.finish(rec,d,order,'failed','blocked')
  end
  local target=op=='recall' and rec.position or op=='move' and command.position
  if target and not near(unit.position,target) then return fly(rec,order,unit,target,tick) end
  local stop,built
  if op=='mine' then
    local done,reason=mining.step(rec,d,order,command,tick,spend,funded)
    if not done then return end
    stop=reason
  elseif op~='move' then
    if not funded(rec,order,bay_cost,tick) then return end
    local reason
    if op=='deploy' then
      if not bays.deploy(rec,d) then reason='engine' end
    elseif op=='recall' then
      if not bays.dock(d) then reason='engine' end
    elseif op=='place' then reason,built=construction.place(rec,d,command,spend)
    elseif op=='remove' then reason=construction.remove(rec,d,command,spend)
    else reason=cargo.transfer(rec,d,command,spend) end
    if d.ticket~=item.id or result.status then return end
    if reason then return orders.finish(rec,d,order,'failed',reason) end
    orders.leave_power(rec,order)
    local buffer=rec.children.buffer
    buffer.energy=buffer.energy-bay_cost
  end
  if result.index==#order.commands then
    if built then result.placed=targets.id(built) end
    orders.finish(rec,d,order,'completed',stop)
  else
    result.index=result.index+1
    result.cycles=order.commands[result.index].op=='mine' and 0 or nil
    order.deposit=nil; order.remaining=nil
    orders.schedule(order,tick+1)
  end
  -- Build handlers run synchronously and may remove the station or the worker.
  if built then script.raise_script_built{entity=built} end
end
scheduler.register_phase('sample','drone-work',function(tick,spend)
  scheduler.drain_clock('drone',tick,spend,nil,work)
end,function(root,tick) return registry.clock_due(root,'drone',tick) and not registry.suspended() end)
return M
