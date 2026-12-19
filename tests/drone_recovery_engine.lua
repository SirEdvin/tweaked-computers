-- Normal flight -> Recovery Mode -> cold Recovery Mode -> normal flight.
local registry=require('scripts.registry')
local scheduler=require('scripts.scheduler')
local bays=require('scripts.drone-bays')
local orders=require('scripts.drone-orders')
local flight=require('scripts.drone-flight')
local panel=require('scripts.ui.drone-warehouse')
local model=require('scripts.ui.peripheral-inspector-model')
local players=require('tests.editor_contract')
local M={}
local start,frozen
local function nop() end
function M.run()
  game.speed=4
  storage.rescue={phase=0}
end
function M.on_configuration_changed()
  local f=storage.rescue
  assert(registry.recovery==(f.phase==1))
  -- The native unit finishes the save tick after on_tick requests the snapshot.
  if registry.recovery then f.x=f.live.entity.position.x end
end
local function station(y)
  local surface=game.surfaces[1]
  local body=assert(surface.create_entity{name='tc-drone-station',position={.5,y},force='player',raise_built=true})
  local r=assert(registry.by_entity(body))
  r.children.buffer.energy=1000000
  local actor=assert(surface.create_entity{name='character',position={.5,y+3},force='player'})
  assert(actor.get_main_inventory().insert{name='tc-drone',count=2}==2)
  for _=1,2 do assert(not bays.register(r,actor,'normal')) end
  return r,registry.get().fleet.drones[r.bays[1]],registry.get().fleet.drones[r.bays[2]]
end
local function launch(r,d,stock)
  assert(bays.deploy(r,d) and d.cargo.insert{name='coal',count=stock}==stock)
  d.fluid={name='water',amount=27,temperature=41}
  orders.submit(nil,r,nil,game.tick,nop,d.id,{op='move',position={x=24.5,y=r.position.y}})
end
local function snapshot(f,name,marker)
  frozen=true; f.phase=f.phase+1
  game.server_save(name); log(marker)
end
local function losses(f)
  local items={}
  for _,e in ipairs(game.surfaces[1].find_entities_filtered{area={{-12,-12},{32,28}},type='item-entity'}) do
    items[e.stack.name]=(items[e.stack.name] or 0)+e.stack.count
  end
  assert(items.coal==9 and items['iron-plate']==17 and items['tc-drone']==1,serpent.line(items))
  local r=f.r
  assert(r.reserved==1 and #r.results==1 and r.results[1].status=='destroyed' and r.results[1].ticket==f.dead)
  assert(not registry.get().fleet.first and not registry.record(f.old.id) and not f.docked.cargo.valid)
  assert(f.air.cargo.get_item_count('coal')==13 and f.air.fluid.amount==27 and f.air.fluid.temperature==41)
end
local function recover(f)
  local r,d=f.r,f.air
  local p=players.player(779,r.body); p.opened=r.body; p.gui.relative=p.gui.screen; p.selected=d.entity
  assert(panel.select(p)); panel.open(p,r)
  local s=model.session(p.index); local frame=p.gui.relative.tc_warehouse
  assert(panel.refresh(p,s,game.tick,nop) and frame.members.items[2][1]=='tc-warehouse.lost')
  assert(frame.tc_adopt.caption[2]==d.id)
  players.with_player(p,function() panel.on_click{player_index=p.index,element=frame.tc_adopt} end)
  assert(d.station==r.id and not d.ticket and d.entity.disabled_by_script and not registry.get().fleet.selected[p.index])
  panel.close(p,s)
  assert(not orders.acknowledge(nil,r,nil,game.tick,nop,f.obsolete))
  flight.on_arrival{unit_number=d.entity.unit_number,tick=game.tick,result=defines.behavior_result.success}
  bays.lost(d.entity.unit_number,f.registration)
  assert(registry.get().fleet.drones[d.id]==d and not d.ticket)
end
function M.on_tick(event)
  if frozen then return end
  local f=storage.rescue
  start=start or event.tick
  local t=event.tick-start
  assert(t<400,'rescue timeout')
  if f.phase==0 and t==1 then
    f.r,f.live,f.victim=station(.5); f.old,f.air,f.docked=station(12.5)
    launch(f.r,f.live,3); launch(f.r,f.victim,9); launch(f.old,f.air,13)
    -- A removed mod can leave a stored name without a fluid prototype.
    f.docked.fluid={name='tc-removed-fluid',amount=8,temperature=25}
    assert(f.docked.cargo.insert{name='iron-plate',count=7}==7 and f.old.body.insert{name='iron-plate',count=10}==10)
    f.dead=f.victim.ticket; f.registration=f.victim.registration; f.obsolete=f.air.ticket
  end
  scheduler.tick(event.tick)
  if f.phase==0 then
    if t<15 then return end
    assert(not registry.suspended() and f.live.entity.position.x>.5 and f.r.children.buffer.energy==40000)
    snapshot(f,'armed','TC_DRONE_ARMED paid flight')
  elseif registry.recovery then
    assert(f.live.entity.disabled_by_script and f.r.children.buffer.energy==40000)
    assert(f.live.entity.position.x==f.x and not f.r.orders[f.live.ticket].result.status)
    if f.phase==1 and t==0 then
      assert(f.victim.entity.die('enemy') and not f.victim.cargo.valid)
      assert(f.old.body.die('enemy') and not f.air.station and not f.air.ticket and f.air.entity.disabled_by_script)
    end
    losses(f)
    if t<20 then return end
    if f.phase==1 then snapshot(f,'suspend','TC_SUSPENDED_OK one spill, one stranded, one paused')
    else snapshot(f,'suspend-again','TC_RESAVED_OK no replay') end
  else
    assert(f.phase==3 and f.r.children.buffer.energy==40000)
    if t==0 then
      losses(f); recover(f); losses(f)
      assert(orders.acknowledge(nil,f.r,nil,event.tick,nop,f.dead) and f.r.reserved==0)
    end
    if #f.r.results==0 then return end
    assert(#f.r.results==1 and f.r.results[1].status=='completed' and f.r.results[1].ticket==f.live.ticket,serpent.line(f.r.results))
    assert(math.abs(f.live.entity.position.x-24.5)<=.5 and f.live.cargo.get_item_count('coal')==3)
    assert(not f.air.ticket and f.air.cargo.get_item_count('coal')==13 and f.air.entity.disabled_by_script)
    frozen=true; log('TC_COLD_OK loss, adoption panel double, suspended paid leg resumed once')
  end
end
return M
