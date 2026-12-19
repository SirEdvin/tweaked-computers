local registry=require('scripts.registry')
local scheduler=require('scripts.scheduler')
local limits=require('scripts.runtime.limits')
local lifecycle=require('scripts.lifecycle')
local shell=require('scripts.runtime.shell')
local bays=require('scripts.drone-bays')
local orders=require('scripts.drone-orders')
local flight=require('scripts.drone-flight')
local model=require('scripts.ui.peripheral-inspector-model')
local panel=require('scripts.ui.drone-warehouse')
local players=require('tests.editor_contract')
local inspector=require('scripts.ui.peripheral-inspector')
local M={}
local loaded=false
function M.run()
  game.speed=10 -- Accelerated simulation, not a timing benchmark.
  local s=game.create_surface('flight',{width=4096,height=512,seed=1,no_enemies_mode=true})
  for i=0,1 do s.request_to_generate_chunks({1040+32*i,16},0) end
  local edge=game.create_surface('shared-frontier',{width=4096,height=512,seed=1,no_enemies_mode=true})
  edge.request_to_generate_chunks({1040,16},0)
  storage.flight={surface=s,edge=edge}
end
function M.on_load() loaded=storage.flight.frozen end
local function run(c,src)
  local ok,err=shell.evaluate(c,src,game.tick,game.tick)
  assert(ok,src..': '..serpent.line(err))
end
local function setup(f)
  local s=f.surface
  local function make(name,x,y)
    return assert(s.create_entity{name=name,position={x,y},force='player',raise_built=true})
  end
  local r=assert(registry.by_entity(make('tc-drone-station',1040.5,16.5)))
  local actor=make('character',1040.5,19)
  assert(actor.get_main_inventory().insert{name='tc-drone',count=3}==3)
  for _=1,3 do assert(not bays.register(r,actor,'normal')) end
  f.r=r; f.start=game.tick; f.buffer=r.children.buffer
  for i,color in ipairs({'red','green'}) do
    local c=assert(registry.by_entity(make('tc-computer-shell',1036.5,13.5+3*i)))
    assert(lifecycle.connector(c,'network',color).connect_to(lifecycle.connector(r,'network',color)))
    c.shell={version=1,id=color,pending={},pending_bytes=0}; f[color]=c
  end
  local drones=registry.get().fleet.drones
  f.a=drones[r.bays[1]]; f.b=drones[r.bays[2]]; f.c=drones[r.bays[3]]
  assert(f.a.cargo.insert{name='coal',count=5}==5)
  local neighbor=assert(registry.by_entity(make('tc-drone-station',1046.5,16.5)))
  local courier=make('character',1046.5,19)
  assert(courier.get_main_inventory().insert{name='tc-drone',count=1}==1)
  assert(not bays.register(neighbor,courier,'normal'))
  neighbor.children.buffer.energy=10000; f.neighbor=neighbor
  local edge=f.edge
  local station=assert(registry.by_entity(edge.create_entity{name='tc-drone-station',position={1040.5,16.5},force='player',raise_built=true}))
  local pilot=assert(edge.create_entity{name='character',position={1040.5,19},force='player'})
  assert(pilot.get_main_inventory().insert{name='tc-drone',count=3}==3)
  station.children.buffer.energy=3000000
  f.frontier=station
  for i=1,3 do
    local problem,d=bays.register(station,pilot,'normal')
    assert(not problem and bays.deploy(station,d))
    orders.submit(nil,station,nil,game.tick,function() end,d.id,{op='move',position={x=1616.5,y=16.5}})
  end
end
local function frontier(f)
  local r=f.frontier
  local requests=registry.get().fleet.requests
  local id,group=next(requests)
  assert(group.count==3 and not next(requests,id) and not f.edge.is_chunk_generated({50,0}))
  assert(not game.forces.player.is_chunk_charted(f.edge,{50,0}) and r.children.buffer.energy==3000000)
  local ticket=next(group.waiters)
  assert(orders.cancel(nil,r,nil,game.tick,function() end,ticket))
  assert(group.count==2 and not group.waiters[ticket] and requests[id]==group)
  assert(game.delete_surface(f.edge))
end
local function inspection(f)
  local r=f.r
  local p=players.player(777,r.body); p.opened=r.body; p.gui.relative=p.gui.screen
  panel.open(p,r)
  local s=model.session(p.index); local frame=p.gui.relative.tc_warehouse
  assert(s.warehouse and frame.identity.text==r.id and frame.identity.read_only)
  assert(panel.refresh(p,s,game.tick,function() end))
  assert(frame.usage.caption[2]==3 and frame.usage.caption[3]==10 and not frame.tc_retrieve.enabled)
  assert(frame.members.items[1][4][1]=='tc-warehouse.waiting_power' and frame.members.items[1][5]==f.a.ticket)
  local prior=frame.members.items
  assert(not pcall(panel.refresh,p,s,game.tick,function() error('refused') end))
  assert(frame.sample.caption[1]=='tc-warehouse.stale' and frame.members.items==prior)
  players.with_player(p,function() inspector.on_closed{player_index=p.index,entity=r.body} end)
  assert(not frame.valid and not model.session(p.index) and not registry.maintenance_next('inspector'))
  log('TC_DRONE_PANEL_OK pending, stale and closed; GUI double')
end
local function admission(f)
  local r=f.r
  for _,color in ipairs({'red','green'}) do
    run(f[color],"s=peripheral.find('drone_station','"..color.."'); a,b,c=table.unpack(s.getFleet().drones); assert(a and b and c)")
  end
  local n=registry.get().next_sequence
  run(f.red,"local ok,e=pcall(s.submit,a,{{op='deploy'},{op='move',position={x=0,y=0,z=1}}}); assert(not ok and e.code=='E_ARGUMENT')")
  run(f.red,"local ok,e=pcall(s.submit,a,{op='move',position={x=2048,y=0}}); assert(not ok and e.code=='E_RANGE')")
  run(f.red,"local t={}; for i=1,1600 do t[i]={op='deploy'} end; local ok,e=pcall(s.submit,a,t); assert(not ok and e.code=='E_LIMIT')")
  local function short(cost) if cost==128 then error('refusal') end end
  assert(not pcall(orders.submit,nil,r,nil,game.tick,short,f.a.id,{op='deploy'}))
  assert(not f.a.ticket and not r.orders and registry.get().next_sequence==n and not registry.maintenance_next('drone'))
  run(f.red,"local t={{op='deploy'},{op='move',position={x=1616.5,y=16.5}}}; trip=s.submit(a,t); t[2].position.x=0; t[1].op='recall'")
  run(f.green,"local ok,e=pcall(s.submit,a,{op='deploy'}); assert(not ok and e.code=='E_BUSY'); other=s.submit(b,{{op='deploy'},{op='deploy'},{op='recall'}})")
  run(f.red,"old=s.submit(c,{op='deploy'}); assert(s.cancel(old) and not s.cancel(old) and s.getResults(old)[1].status=='cancelled')")
  assert(not f.a.entity and not f.b.entity and not f.c.entity and f.buffer.energy==0)
  f.order=r.orders[f.a.ticket]; f.other=r.orders[f.b.ticket]
  assert(f.order.commands[2].position.x==1616.5 and f.order.commands[1].op=='deploy')
  assert(not f.surface.is_chunk_generated({50,0}) and not game.forces.player.is_chunk_charted(f.surface,{50,0}))
end
local function after_reload(f)
  local r=f.r
  assert(f.a.entity.unit_number==f.unit and f.order.leg.start==f.paid and f.buffer.energy==0)
  run(f.green,"local v=s.getResults(other); assert(#v==1 and v[1].status=='failed' and v[1].index==2 and v[1].reason=='blocked'); v[1].index=99")
  run(f.red,"local v=s.getResults(); assert(#v==2 and v[1].ticket==old and v[2].index==2 and not s.acknowledge(trip)); assert(s.acknowledge(old))")
  run(f.green,"assert(s.acknowledge(other)); second=s.submit(b,{op='move',position={x=1616.5,y=16.5}}); third=s.submit(c,{op='deploy'})")
  run(f.red,"assert(not s.acknowledge(old) and not s.cancel(old) and #s.getResults()==0)")
  assert(f.c.ticket and f.b.ticket and #r.results==0 and f.b.entity)
  f.second=r.orders[f.b.ticket]; f.third=r.orders[f.c.ticket]
end
function M.on_tick(event)
  local f,tick=storage.flight,event.tick
  if f.done then return end
  if f.frozen then
    if not loaded then return end
    loaded=false; f.frozen=nil; f.resumed=true; after_reload(f)
  end
  if not f.start then
    assert(tick<600)
    if not (f.edge.is_chunk_generated({32,0}) and f.surface.is_chunk_generated({32,0}) and f.surface.is_chunk_generated({33,0})) then return end
    setup(f)
  end
  local t,r,buffer=tick-f.start,f.r,f.buffer
  if t==12 then
    local root=registry.get(); local spend=scheduler.maintenance(root,tick)
    spend(limits.maintenance_work_per_tick-root.scheduler.render_reserved_work-128)
  end
  scheduler.tick(tick)
  if t==1 then frontier(f)
  elseif t==11 then
    assert(not f.edge.valid and not next(registry.get().fleet.requests) and not registry.record(f.frontier.id))
    log('TC_FRONTIER_OK one shared request, cancel, surface deletion')
    admission(f)
  elseif t==12 then
    assert(registry.maintenance_next('drone').tick==tick and not r.power_head and not f.a.entity and not f.b.entity)
  elseif t==13 then
    assert(r.power_head and r.power_tail~=r.power_head and not f.a.entity and not f.b.entity)
    inspection(f)
    local other=f.neighbor
    orders.submit(nil,other,nil,tick,function() end,other.bays[1],{op='deploy'})
  elseif t==15 then
    assert(f.neighbor.results[1].status=='completed' and f.neighbor.children.buffer.energy==0)
    assert(not f.a.entity and not f.b.entity and buffer.energy==0)
    buffer.energy=20000
  elseif t==31 then
    assert(f.a.entity and f.b.entity and buffer.energy==0 and f.other.result.status=='failed')
    assert(f.order.state=='waiting_power' and r.power_head==f.order)
    buffer.energy=640000
  elseif t==70 then
    assert(f.order.leg and f.a.entity.position.x>1041 and f.a.entity.position.x<1072 and buffer.energy==0)
    f.unit=f.a.entity.unit_number; f.paid=f.order.leg.start; f.frozen=true
    game.server_save('tc03-snapshot'); log('TC_COLD_SNAPSHOT_REQUESTED paid native leg')
  elseif f.resumed and not f.refilled and f.order.state=='waiting_power' then
    assert(math.abs(f.a.entity.position.x-1072.5)<.51 and buffer.energy==0 and not f.surface.is_chunk_generated({50,0}))
    assert(f.second.state=='waiting_power' and f.third.state=='waiting_power' and not f.c.entity)
    f.refilled=t; buffer.energy=10000000
  elseif f.refilled then
    if f.second.leg and not f.cancelled and f.b.entity.position.x>1045 then
      run(f.green,"assert(s.cancel(second) and s.getResults(second)[1].status=='cancelled' and s.acknowledge(second)); back=s.submit(b,{op='recall'})")
      f.cancelled=f.b.entity.position.x
      flight.on_arrival{unit_number=f.b.entity.unit_number,tick=tick,result=defines.behavior_result.success}
      assert(not r.orders[f.b.ticket].result.status)
    end
    if buffer.energy<1000000 then f.refills=(f.refills or 0)+1; buffer.energy=10000000 end
    if f.order.result.status and not f.returning then
      assert(f.order.result.status=='completed',serpent.line(f.order.result))
      assert(f.cancelled and not f.b.entity and f.third.result.status=='completed' and f.refills)
      assert(f.a.entity.unit_number==f.unit and math.abs(f.a.entity.position.x-1616.5)<.51 and f.surface.is_chunk_generated({50,0}))
      run(f.red,"assert(s.getResults(trip)[1].index==2 and s.acknowledge(trip)); home=s.submit(a,{op='recall'}); assert(not s.acknowledge(trip))")
      f.returning=r.orders[f.a.ticket]
    elseif f.returning and f.returning.result.status then
      assert(f.returning.result.status=='completed' and not f.a.entity and f.a.cargo.get_item_count('coal')==5)
      run(f.green,"assert(s.acknowledge(back) and s.acknowledge(third))")
      run(f.red,"assert(s.acknowledge(home) and #s.getResults()==0)")
      assert(not registry.maintenance_next('drone') and not scheduler.hook_ready('sample','drone-work',registry.get(),tick+10000))
      assert(not r.power_head and not r.power_tail and not next(registry.get().fleet.requests or {}))
      f.done=true; log('TC_COLD_OK drone flight ticks='..t..' refills='..f.refills)
    end
  end
  assert(t<7000,'flight deadline '..serpent.line(f.order and f.order.result))
end
return M
