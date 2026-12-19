local registry=require('scripts.registry')
local lifecycle=require('scripts.lifecycle')
local bays=require('scripts.drone-bays')
local M={}
local function station(surface,x,force)
  local b=assert(surface.create_entity{name='tc-drone-station',position={x,-10.5},force=force,raise_built=true})
  return assert(registry.by_entity(b))
end
function M.setup(f,s)
  local r=station(s,.5,'player')
  local actor=assert(s.create_entity{name='character',position={.5,-8},force='player'})
  local quality=prototypes.quality.rare and 'rare' or 'normal'
  local item={name='tc-drone',quality=quality,count=1}
  local inv=actor.get_main_inventory()
  assert(r.body.insert(item)==1 and bays.register(r,actor,quality)=='missing')
  assert(inv.insert(item)==1)
  local err,first=bays.register(r,actor,quality)
  assert(not err and first.quality==quality and inv.get_item_count(item)==0)
  first.fluid={name='water',amount=10,temperature=25}
  assert(bays.retrieve(r,actor,first.id)=='loaded'); first.fluid=nil
  assert(first.cargo.insert{name='coal',count=7}==7 and bays.retrieve(r,actor,first.id)=='loaded')
  first.cargo.clear()
  assert(not bays.retrieve(r,actor,first.id) and inv.get_item_count(item)==1 and not first.cargo.valid)
  assert(bays.retrieve(r,actor,first.id)=='changed')
  local ids={[first.id]=true}
  for i=1,5 do
    if i>1 then assert(inv.insert(item)==1) end
    local problem,d=bays.register(r,actor,quality)
    assert(not problem and not ids[d.id] and d.station==r.id and #d.cargo==16+4*prototypes.quality[quality].level)
    ids[d.id]=true
    if i==1 then
      assert(bays.deploy(r,d) and not bays.deploy(r,d) and d.entity.quality.name==quality)
      assert(bays.retrieve(r,actor,d.id)=='deployed' and not bays.selected(actor,d.entity))
      assert(d.cargo.insert{name='coal',count=9}==9)
      d.fluid={name='water',amount=50,temperature=40}
      f.air=d
    end
  end
  assert(r.body.get_item_count(item)==1 and inv.get_item_count(item)==0 and bays.used(r)==5)
  assert(lifecycle.pickup_warehouse(r,actor)=='occupied')
  f.home=r; f.actor=actor; f.item=item
end
function M.reload(f,replaced)
  local r,actor,d,item=f.home,f.actor,f.air,f.item
  local s=r.body.surface; local inv=actor.get_main_inventory()
  assert(bays.used(r)==5 and f.units[d.entity.unit_number]==d and d.station==r.id)
  for _,id in ipairs(r.bays) do assert(f.drones[id].quality==item.quality and f.drones[id].station==r.id) end
  assert(inv.insert(item)==1)
  if f.upgraded then
    assert(bays.capacity()==3 and bays.register(r,actor,item.quality)=='full' and inv.get_item_count(item)==1)
  end
  assert(r.body.die('enemy') and not registry.record(r.id) and d.entity.valid and not d.station)
  local count=0
  for _,drop in ipairs(s.find_entities_filtered{position=r.position,radius=5,type='item-entity'}) do
    if drop.stack.name=='tc-drone' then assert(drop.stack.quality.name==item.quality); count=count+drop.stack.count end
  end
  assert(count==5 and bays.selected(actor,d.entity)==d.id and d.entity.disabled_by_script)
  local replacement=station(s,.5,'player')
  replaced(f,replacement)
  local foreign=station(s,5.5,'tc-drones-fresh')
  assert(replacement.id~=r.id and bays.used(replacement)==0 and bays.adopt(foreign,actor,d.id)=='access')
  actor.force='tc-drones-fresh'
  assert(not bays.selected(actor,d.entity) and bays.adopt(foreign,actor,d.id)=='changed')
  actor.force='player'
  for i=1,bays.capacity() do
    if i>1 then assert(inv.insert(item)==1) end
    assert(not bays.register(replacement,actor,item.quality))
  end
  assert(bays.adopt(replacement,actor,d.id)=='full' and not d.station)
  assert(not bays.retrieve(replacement,actor,replacement.bays[1]))
  assert(not bays.adopt(replacement,actor,d.id) and d.station==replacement.id and not bays.selected(actor,d.entity))
  assert(d.cargo.get_item_count('coal')==9 and d.fluid.amount==50 and d.fluid.temperature==40)
  assert(d.entity.die('enemy') and not f.drones[d.id] and not d.cargo.valid and not next(f.units))
  assert(bays.used(replacement)==bays.capacity()-1)
  log('TC_DRONE_BAYS_OK quality='..item.quality..' capacity='..bays.capacity())
end
return M
