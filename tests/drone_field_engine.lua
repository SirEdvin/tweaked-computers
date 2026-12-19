local scheduler=require('scripts.scheduler')
local scene=require('tests.drone_work_engine')
local run=scene.evaluate
local construction=require('tests.drone_construction')
local M={}
local loaded=false
function M.run() game.speed=8; storage.field={} end
function M.on_load() loaded=storage.field.frozen end
local function receipt(f,why,cycles,status)
  local result=f.r.orders[f.d.ticket].result
  assert(result.status==(status or (why and 'failed' or 'completed')) and result.reason==why and result.cycles==cycles,serpent.line(result))
  run(f,'assert(s.acknowledge(job))')
end
local function start(f)
  f.ore.amount=10
  f.uranium=assert(game.surfaces[1].create_entity{name='uranium-ore',position={3.5,2.5},amount=2})
  run(f,[[s=peripheral.find('drone_station','red'); home=s.getFleet().station; a,b=table.unpack(s.getFleet().drones)
    job=s.submit(a,{op='deploy'}); other=s.submit(b,{op='deploy'})]])
end
local function first(f,t)
  local buffer=f.r.children.buffer
  if t==12 then start(f)
  elseif t==13 then
    f.r.body.force.mining_drill_productivity_bonus=.1
    run(f,[[assert(s.acknowledge(job) and s.acknowledge(other) and s.getDrone(a).mining_speed==.25)
      iron=s.scan(a,8,{name='iron-ore'})[1].target; uranium=s.scan(a,8,{name='uranium-ore'})[1].target
      local ok,e=pcall(s.submit,a,{{op='recall'},{op='mine',target=iron,until_condition=0}})
      assert(not ok and e.code=='E_RANGE'); job=s.submit(a,{op='mine',target=iron,until_condition=4})]])
    f.energy=buffer.energy
  elseif t>13 and t<=973 then
    local elapsed=t-13
    assert(f.d.cargo.get_item_count('iron-ore')==math.floor(elapsed/240),serpent.line(f.r.orders[f.d.ticket].result))
    if elapsed%240==0 then assert(buffer.energy==f.energy-1500*elapsed and f.ore.amount==10-elapsed/240) end
    if elapsed==960 then
      receipt(f,nil,4)
      run(f,"job=s.submit(a,{op='mine',target=iron,until_condition='depleted'})")
    end
  elseif t==1214 then
    run(f,"assert(s.getDrone(a).cycles==1 and s.cancel(job))")
    receipt(f,nil,1,'cancelled')
    buffer.energy=180000
    run(f,"job=s.submit(a,{op='mine',target=iron,until_condition='depleted'})")
  elseif t==1365 then
    assert(buffer.energy==0 and f.ore.amount==5 and f.d.cargo.get_item_count('iron-ore')==5)
    run(f,"assert(s.getDrone(a).state=='waiting_power' and s.getDrone(a).cycles==0)")
    f.frozen=true; game.server_save('tc03-snapshot'); log('TC_COLD_SNAPSHOT_REQUESTED mining 120 paid ticks, five cycles, half credit')
  end
  assert(t<1400)
end
local function mining(f)
  local buf,d=f.r.children.buffer,f.d
  local order=f.r.orders[d.ticket]
  if not f.resume then
    assert(order.remaining==120 and order.deposit==f.ore and d.productivity['iron-ore']==.5 and buf.energy==0)
    buf.energy=3000000; f.resume=game.tick; f.stage=1
  elseif order.result.status then
    if f.stage==1 then
      receipt(f,'depleted',5,'completed')
      assert(not f.ore.valid and d.cargo.get_item_count('iron-ore')==11 and buf.energy==1380000)
      run(f,"job=s.submit(a,{op='mine',target=uranium,until_condition=1})")
    elseif f.stage==2 then
      receipt(f,'missing_fluid',0); assert(f.uranium.amount==2 and buf.energy==1380000)
      f.r.body.force.mining_drill_productivity_bonus=1
      assert(f.r.children.tank.add_fluid(1,{name='sulfuric-acid',amount=2})==2)
      run(f,[[job=s.submit(a,{{op='loadFluid',target=home,port=1,name='sulfuric-acid',amount=1},
        {op='mine',target=uranium,until_condition=2}})]])
    elseif f.stage==3 then
      receipt(f,'missing_fluid',1)
      assert(f.uranium.amount==1 and not d.fluid and d.cargo.get_item_count('uranium-ore')==2 and buf.energy==650000)
      buf.energy=3000000
      for i=3,#d.cargo do assert(d.cargo[i].set_stack{name='stone',count=50}) end
      d.cargo.find_item_stack('uranium-ore').count=49
      run(f,[[job=s.submit(a,{{op='loadFluid',target=home,port=1,name='sulfuric-acid',amount=1},
        {op='mine',target=uranium,until_condition='full'}})]])
    elseif f.stage==4 then
      receipt(f,'full',0,'completed'); assert(d.fluid.amount==1 and f.uranium.amount==1)
      run(f,"job=s.submit(a,{op='mine',target=uranium,until_condition=1})")
    elseif f.stage==5 then
      receipt(f,'full',0); assert(d.fluid.amount==1 and f.uranium.amount==1)
      d.cargo.clear(); f.b.fluid={name='sulfuric-acid',amount=1,temperature=25}
      run(f,[[job=s.submit(a,{op='mine',target=uranium,until_condition=1}); other=s.submit(b,{op='mine',target=uranium,until_condition=1})]])
    elseif f.stage==6 then
      local left=f.r.orders[f.b.ticket].result
      if not left.status then return end
      assert(not f.uranium.valid and left.cycles+order.result.cycles==1)
      local winner=left.cycles==1 and left or order.result
      local loser=left.cycles==0 and left or order.result
      assert(winner.status=='completed' and loser.status=='failed' and loser.reason=='depleted')
      assert(d.cargo.get_item_count('uranium-ore')+f.b.cargo.get_item_count('uranium-ore')==2)
      assert((d.fluid or f.b.fluid).amount==1 and not (d.fluid and f.b.fluid))
      run(f,'assert(s.acknowledge(job) and s.acknowledge(other))')
      log('TC_DRONE_MINING_OK 240 ticks, 360 kJ, 10 iron cycles, 11 ore, acid and last-unit race')
      return true
    end
    f.stage=f.stage+1
  end
end
function M.on_tick(event)
  local f=storage.field
  if f.done or f.frozen and not loaded then return end
  if not f.start then scene.setup(f) end
  scheduler.tick(event.tick)
  if not f.frozen then first(f,event.tick-f.start); return end
  if not f.build and mining(f) then f.build=event.tick end
  if f.build and construction.tick(f,run,receipt) then f.done=true; log('TC_COLD_OK drone field work') end
  assert(event.tick-f.resume<2600,'field deadline')
end
return M
