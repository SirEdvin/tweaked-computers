local bays=require('scripts.drone-bays')
local targets=require('scripts.drone-targets')
local orders=require('scripts.drone-orders')
local M={}

-- Only deterministic solid products can be reserved before native mining.
local function product(e,props)
  local products=props.products
  local p=products and #products==1 and products[1]
  if not p or p.type~='item' or not p.amount or p.amount<1 or p.independent_probability~=1
    or p.shared_probability.min~=0 or p.shared_probability.max~=1 or p.extra_count_fraction or p.quality_change
    or p.quality_min or p.quality_max or e.quality.name~='normal' or prototypes.item[p.name].type~='item'
    or prototypes.item[p.name].get_spoil_ticks()>0 or props.mining_trigger then return end
  return p
end

local function stop(rec,d,order,reason)
  local goal=order.commands[order.result.index].until_condition
  if reason==goal then return true,reason end
  orders.finish(rec,d,order,'failed',reason)
end

function M.step(rec,d,order,c,tick,spend,funded)
  local result=order.result
  local ore,why=targets.resolve(rec,d,c.target,spend)
  if not ore then
    if order.deposit and not order.deposit.valid and why=='invalid_target' then why='depleted' end
    return stop(rec,d,order,why)
  end
  if ore.type~='resource' or ore.prototype.infinite_resource or d.blocked then return stop(rec,d,order,'incompatible') end
  local props=ore.prototype.mineable_properties
  local p=product(ore,props)
  if not p or not props.minable or not ore.minable_flag then return stop(rec,d,order,'blocked') end
  local name,force=ore.name,rec.body.force
  local credit=(d.productivity and d.productivity[name] or 0)+math.max(0,force.mining_drill_productivity_bonus)
  local whole=math.floor(credit+1e-12)
  local bonus=whole*(p.amount-(p.ignored_by_productivity or 0))
  local slots=bays.capacity_for(force,d.quality)
  spend(4*(slots+#d.cargo))
  bays.resize(d,slots)
  if #d.cargo>slots or d.cargo.get_insertable_count(p.name)<p.amount+bonus then return stop(rec,d,order,'full') end
  -- A native drill withdraws one batch for ten cycles. Charge only a completed cycle.
  local fluid=d.fluid
  local cost=(props.fluid_amount or 0)/10
  if props.required_fluid and (not fluid or fluid.name~=props.required_fluid or fluid.amount<cost) then
    return stop(rec,d,order,'missing_fluid')
  end
  local remaining=order.remaining or math.max(1,math.ceil(props.mining_time*60/bays.mining_speed))
  if remaining>0 then
    local ticks=math.min(15,remaining)
    if not funded(rec,order,ticks*1500,tick) then return end
    orders.leave_power(rec,order)
    local buffer=rec.children.buffer
    buffer.energy=buffer.energy-ticks*1500
    order.deposit=ore; order.remaining=remaining-ticks
    if order.remaining>0 then orders.schedule(order,tick+ticks); return end
    if ticks>1 then orders.schedule(order,tick+ticks-1); return end
  end
  local before,stock=d.cargo.get_item_count(p.name),ore.amount
  -- The native boolean is false even after a successful non-final resource cycle.
  ore.mine{inventory=d.cargo,force=false}
  if d.cargo.get_item_count(p.name)~=before+p.amount or (ore.valid and ore.amount or 0)~=stock-1 then
    return stop(rec,d,order,'engine')
  end
  if props.required_fluid then
    fluid.amount=fluid.amount-cost
    if fluid.amount==0 then d.fluid=nil end
  end
  d.productivity=d.productivity or {}; d.productivity[name]=math.max(0,credit-whole)
  result.cycles=result.cycles+1; order.remaining=nil
  if bonus>0 and d.cargo.insert{name=p.name,count=bonus}~=bonus then return stop(rec,d,order,'engine') end
  if result.cycles==c.until_condition then return true end
  if not ore.valid then
    if c.until_condition=='full' and d.cargo.get_insertable_count(p.name)<p.amount then return true,'full' end
    return stop(rec,d,order,'depleted')
  end
  orders.schedule(order,tick+1)
end
return M
