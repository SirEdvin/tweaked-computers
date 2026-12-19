local bays=require('scripts.drone-bays')
local targets=require('scripts.drone-targets')
local registry=require('scripts.registry')
local M={}
local function quarantine(d,e,c,before)
  local fleet=registry.get().fleet
  fleet.blocked=fleet.blocked or {}
  d.blocked=c.target or d.id
  fleet.blocked[d.blocked]={entity=e,drone=d.id,command=c,before=before,tick=game.tick}
  log('Drone transfer rollback failed: '..d.id..' '..d.blocked..' at tick '..game.tick)
  return 'engine'
end
local function count(stack) return stack.valid_for_read and stack.count or 0 end
local function last(inv) return inv.supports_bar() and inv.get_bar()-1 or #inv end
local function matches(s,item)
  return s.valid_for_read and s.name==item.name and s.quality.name==(item.quality or 'normal')
end
local function items(d,e,c,slots,spend)
  local take=c.op=='take'
  if take and c.store=='input' or not take and c.store=='output' then return 'incompatible' end
  local inv=targets.inventory(e,c.store)
  if not inv or #inv==0 then return 'incompatible' end
  spend(8*(#inv+#d.cargo+slots))
  bays.resize(d,slots)
  if take and #d.cargo>slots then return 'full' end
  local src,dst=d.cargo,inv
  if take then src,dst=inv,d.cargo end
  local available,requested=0,c.count
  local from,to=last(src),take and slots or last(dst)
  for i=1,from do
    local s=src[i]
    if matches(s,c.item) then available=available+s.count end
    if available>=requested then break end
  end
  if available<requested then return 'missing_stock' end
  if not take and not dst.can_insert{name=c.item.name,quality=c.item.quality,count=1} then return 'incompatible' end
  local moves,used={},{}
  local stack_size=not take and c.store=='modules' and 1 or prototypes.item[c.item.name].stack_size
  -- Plan every slot before moving anything. Only combine ordinary, identical stacks.
  for i=1,from do
    local s=src[i]
    if matches(s,c.item) then
      local left=math.min(s.count,requested)
      for j=1,to do
        spend(4)
        local dest=dst[j]
        local prior=used[j]
        local n=prior and prior.amount or count(dest)
        local base=prior and prior.stack or (dest.valid_for_read and dest)
        if n<stack_size and (not base or matches(base,c.item) and base.type=='item' and s.health==base.health
          and base.spoil_tick==s.spoil_tick) and dest.can_set_stack{name=s.name,quality=s.quality.name,count=1} then
          local amount=math.min(stack_size-n,left)
          moves[#moves+1]={i=i,j=j,amount=amount}
          used[j]={stack=base or s,amount=n+amount}
          left=left-amount; requested=requested-amount
          if left==0 then break end
        end
      end
      if left>0 then return 'full' end
      if requested==0 then break end
    end
  end
  for k,m in ipairs(moves) do
    local a,b=src[m.i],dst[m.j]
    m.from=count(a); m.to=count(b)
    if not b.transfer_stack(a,m.amount) or count(a)~=m.from-m.amount or count(b)~=m.to+m.amount then
      for n=k,1,-1 do
        local prev=moves[n]
        local source,dest=src[prev.i],dst[prev.j]
        local moved=prev.from-count(source)
        if moved>0 and count(dest)==prev.to+moved then source.transfer_stack(dest,moved) end
        if count(source)~=prev.from or count(dest)~=prev.to then return quarantine(d,e,c,moves) end
      end
      return 'engine'
    end
  end
  bays.resize(d,slots)
end
local function compatible(e,fluid)
  if e.type~='assembling-machine' and e.type~='furnace' then return true end
  local recipe=e.get_recipe()
  if not recipe then return false end
  for _,v in ipairs(recipe.ingredients) do
    if v.type=='fluid' and v.name==fluid.name then
      return (not v.temperature or fluid.temperature==v.temperature)
        and (not v.minimum_temperature or fluid.temperature>=v.minimum_temperature)
        and (not v.maximum_temperature or fluid.temperature<=v.maximum_temperature)
    end
  end
  return false
end
local function fluids(d,e,c,capacity)
  local tank,i,n=targets.tank(e),c.port,c.amount
  local port=targets.port(tank,i)
  local load=c.op=='loadFluid'
  if not port or port.direction==(load and 'input' or 'output') or port.filter and port.filter~=c.name then return 'incompatible' end
  local held,world=d.fluid,port.fluid
  if held and held.name~=c.name or world and world.name~=c.name then return 'incompatible' end
  local stock,filled=world and world.amount or 0,held and held.amount or 0
  if n>(load and stock or filled) then return 'missing_stock' end
  if load and filled+n>capacity or not load and stock+n>port.capacity then return 'full' end
  if not load and not compatible(e,held) then return 'incompatible' end
  -- The selected port limits the transfer, but connected pipes redistribute its contents immediately.
  local segment=tank.has_fluid_segment(i)
  local read=segment and tank.get_fluid_segment_fluid or tank.get_fluid
  local before=read(i)
  local total=before and before.amount or 0
  local outside=load and total-n or total+n
  local inside=load and filled+n or filled-n
  if outside==total or inside==filled then return 'incompatible' end
  local moved,temperature
  if load then
    local removed=tank.remove_fluid(i,n)
    moved=removed and removed.amount or 0
    temperature=((held and held.temperature or 0)*filled+world.temperature*n)/inside
  else
    moved=tank.add_fluid(i,{name=c.name,amount=n,temperature=held.temperature})
    temperature=held.temperature
  end
  local after=read(i)
  if moved~=n or math.abs((after and after.amount or 0)-outside)>1e-8*n then
    local restore=segment and tank.set_fluid_segment_fluid or tank.set_fluid
    local clear=segment and tank.clear_fluid_segment_fluid or tank.clear_fluid
    if before then restore(i,before) else clear(i) end
    local check=read(i)
    if (check and check.amount or 0)~=total or check and (check.name~=before.name or check.temperature~=before.temperature) then
      return quarantine(d,e,c,before)
    end
    return 'engine'
  end
  d.fluid=inside>0 and {name=c.name,amount=inside,temperature=temperature} or nil
end
local function drop(d,c,spend)
  local unit,pos=d.entity,c.position
  if not unit or not targets.in_reach(unit.position,pos) then return 'out_of_reach' end
  local surface=unit.surface
  spend(4*#d.cargo)
  local stack=d.cargo.find_item_stack{name=c.item.name,quality=c.item.quality or 'normal'}
  if not stack then return 'missing_stock' end
  local params={name='item-on-ground',position=pos,stack={name=stack.name,count=1,quality=stack.quality.name}}
  -- The engine can put the item on a belt instead of returning a ground entity.
  local x,y=math.floor(pos.x),math.floor(pos.y)
  if not targets.generated(surface,pos) or not surface.can_place_entity(params)
    or surface.count_entities_filtered{area={{x,y},{x+1,y+1}},collision_mask='transport_belt',limit=1}>0 then return 'blocked' end
  local ground=surface.create_entity(params)
  if not ground then return 'engine' end
  -- Clearing the ground stack destroys its entity. Swap in a native one-item split instead.
  local split=game.create_inventory(1)
  local moved=split[1].transfer_stack(stack,1) and ground.stack.swap_stack(split[1])
  if not moved then
    ground.destroy()
    if split[1].valid_for_read and not stack.transfer_stack(split[1]) then return quarantine(d,nil,c,split) end
  end
  split.destroy()
  if not moved then return 'engine' end
end
function M.transfer(rec,d,c,spend)
  local blocked=registry.get().fleet.blocked
  if d.blocked or blocked and blocked[c.target] then return 'blocked' end
  if c.op=='drop' then return drop(d,c,spend) end
  local e,reason=targets.resolve(rec,d,c.target,spend)
  if not e then return reason end
  if c.op=='setRecipe' then return targets.configure(e,c) end
  local slots,capacity=bays.capacity_for(rec.body.force,d.quality)
  if c.store then return items(d,e,c,slots,spend) end
  return fluids(d,e,c,capacity)
end
return M
