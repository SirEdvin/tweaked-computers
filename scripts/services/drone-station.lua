local peripheral=require('scripts.services.peripheral')
local limits=require('scripts.runtime.limits')
local validate=require('scripts.runtime.validate')
local arity=validate.arity
local errors=require('scripts.runtime.errors')
local targets=require('scripts.drone-targets')
local bays=require('scripts.drone-bays')
local orders=require('scripts.drone-orders')
local registry=require('scripts.registry')
local scheduler=require('scripts.scheduler')
local runtime=require('scripts.runtime.computer')
local lifecycle=require('scripts.lifecycle')
local network=require('scripts.network')
local methods={submit=orders.submit,cancel=orders.cancel,getResults=orders.getResults,acknowledge=orders.acknowledge}
function methods.getLimits(_,_,_,_,spend)
  local result={}
  for k,v in pairs(limits) do spend(#k+1); result[k]=v end
  return result
end
function methods.getFleet(_,rec,_,_,spend,...)
  arity(select('#',...),0)
  local drones={}
  for i,id in ipairs(rec.bays or {}) do spend(#id+1); drones[i]=id end
  return {station=rec.id,capacity=bays.capacity(),drones=drones,reserved=rec.reserved or 0,
    energy=rec.children.buffer.energy}
end
local function local_worker(rec,id,deployed)
  local d=orders.worker(rec,id)
  local u=d.entity
  if not u and deployed or u and (not u.valid or u.surface_index~=rec.surface_index or u.force_index~=rec.force_index
    or registry.get().fleet.units[u.unit_number]~=d) then errors.raise('E_UNREACHABLE','drone not in scope') end
  return d
end
function methods.getDrone(_,rec,_,_,spend,...)
  arity(select('#',...),1)
  local d=local_worker(rec,...)
  local order=d.ticket and rec.orders[d.ticket]
  local force=rec.body.force
  local slots,tank=bays.capacity_for(force,d.quality)
  return {id=d.id,quality=d.quality,docked=not d.entity,position=(d.entity or rec.body).position,
    slots=slots,tank_capacity=tank,flight_speed=bays.speed(force,d.quality),mining_speed=bays.mining_speed,reach=bays.reach,
    cargo=targets.stacks(d.cargo,spend),fluid=d.fluid,state=order and order.state or 'idle',ticket=d.ticket,
    index=order and order.result.index,cycles=order and order.result.cycles}
end
function methods.scan(_,rec,_,_,spend,...)
  local id,radius,filter=...
  if select('#',...)~=3 then arity(select('#',...),2) end
  local d=local_worker(rec,id,true)
  if not errors.finite(radius) then errors.raise('E_ARGUMENT','finite radius required') end
  if radius<0 or radius>bays.reach then errors.raise('E_RANGE','radius outside drone reach') end
  if filter==nil then filter={} end
  validate.fields(filter,{name=true,type=true})
  for _,v in pairs(filter) do
    if type(v)~='string' or v=='' then errors.raise('E_ARGUMENT','nonempty filter required') end
  end
  if filter.name and not prototypes.entity[filter.name] or filter.type and not defines.prototypes.entity[filter.type] then
    errors.raise('E_RANGE','unknown entity filter')
  end
  return targets.scan(rec,d.entity,radius,filter,spend)
end
function methods.getTile(_,rec,_,_,spend,...)
  arity(select('#',...),2)
  local id,p=...
  local u=local_worker(rec,id,true).entity
  validate.fields(p,{x=true,y=true})
  if not errors.finite(p.x) or not errors.finite(p.y) then errors.raise('E_ARGUMENT','finite x and y required') end
  if not targets.in_reach(u.position,p) then errors.raise('E_UNREACHABLE','tile out of reach') end
  if not targets.generated(u.surface,p) then errors.raise('E_NOT_FOUND','terrain not generated') end
  return u.surface.get_tile(p).name
end
local function target(rec,spend,id,key)
  local d=local_worker(rec,id)
  if type(key)~='string' or key=='' then errors.raise('E_ARGUMENT','nonempty target required') end
  local e,reason=targets.resolve(rec,d,key,spend)
  if not e then errors.raise(reason=='out_of_reach' and 'E_UNREACHABLE' or 'E_NOT_FOUND',reason) end
  return e
end
function methods.inspect(_,rec,_,_,spend,...)
  arity(select('#',...),2)
  local id,key=...
  return targets.inspect(target(rec,spend,id,key),key,spend)
end
function methods.inspectInventory(_,rec,_,_,spend,...)
  arity(select('#',...),3)
  local id,key,store=...
  if type(store)~='string' or store=='' then errors.raise('E_ARGUMENT','store required') end
  local inv=targets.inventory(target(rec,spend,id,key),store)
  if not inv or #inv==0 then errors.raise('E_UNSUPPORTED','store not available') end
  return targets.stacks(inv,spend)
end
local function describe(rec,_,info)
  info.powered=info.powered and rec.children.buffer.energy>0
  return info
end
peripheral.register_type('drone_station',{methods=methods,describe=describe})

local function retire(c,sub,spend)
  local fleet=registry.get().fleet
  local listeners=fleet and fleet.listeners
  if not listeners then return end
  if spend then spend(#listeners*2+1) end
  local keep=0
  for i,entry in ipairs(listeners) do
    if entry.computer~=c.id or sub and entry.sub~=sub then
      keep=keep+1; listeners[keep]=entry
    end
  end
  for i=#listeners,keep+1,-1 do listeners[i]=nil end
end
runtime.register_subscription_lifecycle('drone_complete',function(c,sub,adding,spend)
  if not adding then return retire(c,sub,spend) end
  local fleet=registry.get().fleet
  fleet.listeners=fleet.listeners or {}
  fleet.listeners[#fleet.listeners+1]={computer=c.id,run=c.run_id,sub=sub}
end)
registry.register_cleanup('drone-listeners',function(c) if c.kind=='computer' then retire(c) end end)
local wires={'red','green'}
local function deliver(rec,notice,entry,tick,spend,red,green)
  local try_red=not red or red[entry.computer]
  local try_green=not green or green[entry.computer]
  if not try_red and not try_green then return end
  local c=registry.record(entry.computer)
  if not c or c.status~='running' or c.run_id~=entry.run or c.subscriptions[entry.sub.id]~=entry.sub
    or c.surface_index~=rec.surface_index or c.force_index~=rec.force_index or not lifecycle.available(c) then return end
  for _,wire in ipairs(wires) do
    if (wire=='red' and not try_red) or (wire=='green' and not try_green) then goto continue end
    local ok,target=pcall(peripheral.authority,c,rec.id,wire,spend)
    if not ok then
      if type(target)~='table' or not target.code then error(target,0) end
      if target.code=='E_NETWORK_PENDING' or target.code=='E_BUSY' then return 'pending' end
      if target.code~='E_LIMIT' and target.code~='E_UNREACHABLE' then error(target,0) end
    elseif target==rec then
      runtime.enqueue(c,entry.sub.handler,{name='drone_complete',peripheral=rec.id,wire=wire,
        completed_tick=notice.tick,count=notice.count},tick,spend)
      return
    end
    ::continue::
  end
end
-- Wait until the next tick to include cancellations from all callbacks this tick.
local function notify(tick,spend)
  local fleet=registry.get().fleet
  while fleet.first and fleet.first.tick<tick do
    local notice=fleet.first
    local rec=registry.record(notice.station)
    spend(64+#fleet.listeners)
    if rec and rec.generation==notice.generation and lifecycle.available(rec) then
      local red,green
      if #fleet.listeners>1 then
        red=network.candidates(rec,'red',spend)
        green=network.candidates(rec,'green',spend)
      end
      for _,entry in ipairs(fleet.listeners) do
        local seq=entry.sub.sequence
        if seq>=notice.limit then break end
        if seq>notice.after then
          if deliver(rec,notice,entry,tick,spend,red,green)=='pending' then return end
          notice.after=seq
        end
      end
    end
    if rec and rec.notice==notice then rec.notice=nil end
    fleet.first=notice.next
    if not fleet.first then fleet.last=nil end
  end
end
scheduler.register_phase('notifications','drone-complete',notify,function(root,tick)
  local first=root.fleet and root.fleet.first
  return first and first.tick<tick and not registry.suspended()
end)
return methods
