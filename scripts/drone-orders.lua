-- The peripheral guard supplies detached, byte-limited Data. No caller owns this queue.
local registry=require('scripts.registry')
local validate=require('scripts.runtime.validate')
local errors=require('scripts.runtime.errors')
local M={}
local bay={op=true}
local items={op=true,target=true,store=true,item=true,count=true}
local fluid={op=true,target=true,port=true,name=true,amount=true}
local stores={cargo=true,input=true,output=true,fuel=true,modules=true}
local shapes={deploy=bay,recall=bay,move={op=true,position=true},take=items,put=items,loadFluid=fluid,unloadFluid=fluid,
  drop={op=true,item=true,position=true},place={op=true,item=true,position=true,direction=true},remove={op=true,target=true},
  mine={op=true,target=true,until_condition=true},setRecipe={op=true,target=true,recipe=true,quality=true}}
local function identity(id)
  if type(id)~='string' or id=='' then errors.raise('E_ARGUMENT','nonempty ID required') end
  return id
end
function M.worker(rec,id)
  local d=registry.get().fleet.drones[identity(id)]
  if not d or d.station~=rec.id then errors.raise('E_NOT_FOUND','drone not at this station') end
  return d
end
local function command(c,rec,map)
  validate.plain_table(c)
  local allowed=shapes[c.op]
  if not allowed then errors.raise('E_ARGUMENT','invalid drone operation') end
  validate.fields(c,allowed)
  if allowed.target then identity(c.target) end
  if allowed.item then
    validate.fields(c.item,{name=true,quality=true})
    local q=c.item.quality
    if not prototypes.item[identity(c.item.name)] or q~=nil and not prototypes.quality[identity(q)] then
      errors.raise('E_RANGE','unknown item or quality')
    end
  end
  if allowed==items then
    if not stores[identity(c.store)] or not errors.integer(c.count,1,9007199254740991) then
      errors.raise('E_RANGE','invalid item transfer')
    end
  elseif allowed==fluid then
    if not prototypes.fluid[identity(c.name)] or not errors.integer(c.port,1,4294967295)
      or not errors.finite(c.amount) or c.amount<=0 then errors.raise('E_RANGE','invalid fluid transfer') end
  elseif c.op=='mine' then
    local goal=c.until_condition
    if goal~='full' and goal~='depleted' and not errors.integer(goal,1,9007199254740991) then
      errors.raise('E_RANGE','invalid mining condition')
    end
  elseif c.op=='setRecipe' then
    if c.recipe==nil and c.quality~=nil then errors.raise('E_ARGUMENT','quality requires a recipe') end
    if c.recipe~=nil and not prototypes.recipe[identity(c.recipe)] or c.quality~=nil and not prototypes.quality[identity(c.quality)] then
      errors.raise('E_RANGE','unknown recipe or quality')
    end
  elseif allowed.position then
    if c.op=='place' and c.direction~='north' and c.direction~='east' and c.direction~='south' and c.direction~='west' then
      errors.raise('E_ARGUMENT','cardinal direction required')
    end
    local p=c.position
    validate.fields(p,{x=true,y=true})
    if not errors.finite(p.x) or not errors.finite(p.y) then errors.raise('E_ARGUMENT','finite x and y required') end
    map=map or rec.body.surface.map_gen_settings
    local w=map.width>0 and map.width/2 or 1000000
    local h=map.height>0 and map.height/2 or 1000000
    if p.x< -w or p.x>=w or p.y< -h or p.y>=h then errors.raise('E_RANGE','position outside map') end
  end
  return map
end
function M.submit(_,rec,_,tick,spend,...)
  validate.arity(select('#',...),2)
  local id,list=...
  local d=M.worker(rec,id)
  validate.plain_table(list)
  if list.op~=nil then list={list} end
  if #list==0 then errors.raise('E_ARGUMENT','nonempty command sequence required') end
  local map
  for _,c in ipairs(list) do spend(32); map=command(c,rec,map) end
  if d.ticket then errors.raise('E_BUSY','drone has an order or unread result') end
  spend(128)
  registry.maintenance_clock('drone')
  local ticket='t-'..string.format('%d',registry.sequence())
  local order={station=rec.id,generation=rec.generation,commands=list,state='working',
    result={ticket=ticket,drone=id,index=1,cycles=list[1].op=='mine' and 0 or nil}}
  registry.maintenance_set('drone',ticket,order,tick+1)
  rec.orders=rec.orders or {}; rec.orders[ticket]=order; d.ticket=ticket
  return ticket
end
function M.schedule(order,tick)
  registry.maintenance_set('drone',order.result.ticket,order,tick)
end
-- Only the oldest unfunded order retries. New work cannot take its refill.
function M.leave_power(rec,order)
  if order.state~='waiting_power' then return end
  local prev,next_order=order.prev,order.next
  if prev then prev.next=next_order else
    rec.power_head=next_order
    if next_order then M.schedule(next_order,game.tick+1) end
  end
  if next_order then next_order.prev=prev else rec.power_tail=prev end
  order.prev=nil; order.next=nil; order.state='working'
end
function M.leave_terrain(order)
  if not order.chunk then return end
  local requests=registry.get().fleet.requests
  local group=requests[order.chunk]
  group.waiters[order.result.ticket]=nil
  group.count=group.count-1
  if group.count==0 then
    registry.maintenance_remove('drone',order.chunk)
    requests[order.chunk]=nil
  end
  order.chunk=nil; order.state='working'
end
function M.stop(rec,d,order)
  registry.maintenance_remove('drone',order.result.ticket)
  M.leave_power(rec,order); M.leave_terrain(order)
  if order.leg and d.entity and d.entity.valid then
    order.leg=nil
    if d.entity.health>0 then d.entity.commandable.set_command{type=defines.command.stop,distraction=defines.distraction.none} end
    d.entity.disabled_by_script=true
  end
end
function M.finish(rec,d,order,status,reason)
  local result=order.result
  if result.status then return end
  M.stop(rec,d,order)
  order.commands=nil; order.deposit=nil; order.remaining=nil; order.state='result'
  result.status=status; result.reason=reason; result.completed_tick=game.tick
  rec.results=rec.results or {}; rec.results[#rec.results+1]=result
  local fleet=registry.get().fleet
  if registry.suspended() or not fleet.listeners or #fleet.listeners==0 then return end
  local notice=rec.notice
  if not notice or notice.tick~=game.tick then
    notice={tick=game.tick,station=rec.id,generation=rec.generation,count=0,after=0,limit=registry.get().next_sequence}
    if fleet.last then fleet.last.next=notice else fleet.first=notice end
    fleet.last=notice; rec.notice=notice
  end
  notice.count=notice.count+1
end
function M.cancel(_,rec,_,_,spend,...)
  validate.arity(select('#',...),1)
  local id=identity(...)
  local order=rec.orders and rec.orders[id]
  if not order or order.result.status then return false end
  spend(128)
  M.finish(rec,M.worker(rec,order.result.drone),order,'cancelled')
  return true
end
function M.getResults(_,rec,_,_,spend,...)
  if select('#',...)>1 then errors.raise('E_ARGUMENT','at most one ticket') end
  local id=...
  if id~=nil then identity(id) end
  local results={}
  for _,result in ipairs(rec.results or {}) do
    spend(4)
    if not id or result.ticket==id then results[#results+1]=result end
  end
  return results
end
function M.acknowledge(_,rec,_,_,spend,...)
  validate.arity(select('#',...),1)
  local id=identity(...)
  local order=rec.orders and rec.orders[id]
  if not order or not order.result.status then return false end
  spend(16+#rec.results*2)
  for i,result in ipairs(rec.results) do
    if result==order.result then
      local d=registry.get().fleet.drones[result.drone]
      if d and d.station==rec.id and d.ticket==id then d.ticket=nil
      else rec.reserved=rec.reserved-1 end
      table.remove(rec.results,i); rec.orders[id]=nil
      return true
    end
  end
  return false
end
return M
