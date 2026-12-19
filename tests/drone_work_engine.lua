local registry=require('scripts.registry')
local scheduler=require('scripts.scheduler')
local lifecycle=require('scripts.lifecycle')
local shell=require('scripts.runtime.shell')
local bays=require('scripts.drone-bays')
local cargo=require('tests.drone_cargo')
local M={}
local loaded=false
function M.run()
  game.speed=4
  storage.work={}
end
function M.on_load() loaded=storage.work.frozen end
local function run(f,src)
  local ok,err=shell.evaluate(f.c,src,game.tick,game.tick)
  assert(ok,src..': '..serpent.line(err))
end
local function make(name,x,y,force)
  return assert(game.surfaces[1].create_entity{name=name,position={x,y},force=force or 'player',raise_built=true})
end
local function ore()
  return assert(game.surfaces[1].create_entity{name='iron-ore',position={3.5,1.5},amount=7})
end
local function setup(f)
  f.start=game.tick
  local s=game.surfaces[1]
  for _,e in ipairs(s.find_entities_filtered{area={{-10,-10},{11,11}}}) do if e.valid then e.destroy() end end
  local r=assert(registry.by_entity(make('tc-drone-station',.5,.5)))
  f.r=r; f.c=assert(registry.by_entity(make('tc-computer-shell',-3.5,.5)))
  assert(lifecycle.connector(f.c,'network','red').connect_to(lifecycle.connector(r,'network','red')))
  f.c.shell={version=1,id='work',pending={},pending_bytes=0}
  local actor=make('character',.5,3.5)
  for _,quality in ipairs({'normal',prototypes.quality.rare and 'rare' or 'normal'}) do
    assert(actor.get_main_inventory().insert{name='tc-drone',quality=quality,count=1}==1)
    assert(not bays.register(r,actor,quality))
  end
  f.d=registry.get().fleet.drones[r.bays[1]]; f.b=registry.get().fleet.drones[r.bays[2]]
  f.chest=make('steel-chest',3.5,.5); f.enemy=make('steel-chest',-2.5,-1.5,'enemy')
  assert(f.chest.insert{name='coal',count=61}==61 and f.enemy.insert{name='coal',count=15}==15)
  f.ore=ore(); f.dock=make('tc-drone-dock',.5,-4.5)
  f.machine=make('assembling-machine-3',5.5,4.5); f.machine.set_recipe('processing-unit')
  f.tank=make('storage-tank',-4.5,4.5)
  r.children.buffer.energy=10000000
end
local function survey(f)
  run(f,[[s=peripheral.find('drone_station','red'); home=s.getFleet().station; a,b=table.unpack(s.getFleet().drones)
    local v=s.getDrone(a); assert(v.docked and v.slots==16 and v.tank_capacity==1000 and v.reach==8 and v.flight_speed==.25)
    assert(v.state=='idle' and not v.ticket and v.position.x==.5 and #v.cargo==0)
    local w=s.inspect(a,home); assert(w.ports[1].capacity==25000 and w.stores[1]=='cargo' and not w.crafting)
    local ok,e=pcall(s.scan,a,1); assert(not ok and e.code=='E_UNREACHABLE')
    assert(select('#',s.getFleet())==1 and select('#',s.getLimits())==1 and select('#',s.getDrone(a))==1)
    assert(select('#',s.inspect(a,home))==1 and select('#',s.inspectInventory(a,home,'cargo'))==1)
    assert(select('#',s.getResults(nil))==1 and #s.getResults()==0)
    local submitted=table.pack(s.submit(a,{op='deploy'})); assert(submitted.n==1); start=submitted[1] ]])
end
local function local_reads(f)
  run(f,[[assert(#s.getResults(nil)==1 and select('#',s.cancel(start))==1)
    assert(select('#',s.acknowledge(start))==1 and not s.acknowledge(start))
    local v=s.getDrone(a); assert(not v.docked and select('#',s.getTile(a,v.position))==1 and s.getTile(a,v.position))
    assert(select('#',s.scan(a,0,nil))==1)
    assert(#s.scan(a,0,nil)==1 and s.scan(a,0)[1].target==home)
    local ok,e=pcall(s.scan,a,9); assert(not ok and e.code=='E_RANGE')
    ok,e=pcall(s.getTile,a,{x=999,y=0}); assert(not ok and e.code=='E_UNREACHABLE')
    ok,e=pcall(s.scan,a,5,{force='enemy'}); assert(not ok and e.code=='E_ARGUMENT')
    assert(#s.scan(a,8,{name='tc-drone-tank'})==0 and #s.scan(a,8,{type='character'})==0)
    local chests=s.scan(a,8,{type='container',name='steel-chest'}); assert(#chests==1 and chests[1].position.x==3.5)
    box=chests[1].target; local stacks=s.inspectInventory(a,box,'cargo'); assert(#stacks==2 and stacks[1].slot==1 and stacks[2].count==11)
    stacks[1].count=0; assert(s.inspectInventory(a,box,'cargo')[1].count==50)
    ok,e=pcall(s.inspectInventory,a,box,'fuel'); assert(not ok and e.code=='E_UNSUPPORTED')
    local patch=s.scan(a,8,{type='resource'}); assert(#patch==1 and patch[1].remaining==7)
    iron=patch[1].target; assert(s.inspect(a,iron).remaining==7)
    dock=s.scan(a,8,{name='tc-drone-dock'})[1].target; assert(s.inspect(a,dock).ports[1].capacity==25000)
    ok,e=pcall(s.inspect,b,dock); assert(not ok and e.code=='E_UNREACHABLE')
    asm=s.scan(a,8,{type='assembling-machine'})[1].target; local m=s.inspect(a,asm)
    assert(m.recipe.name=='processing-unit' and m.recipe.quality=='normal' and m.can_set_recipe)
    assert(m.ports[1].direction=='input' and m.ports[1].filter=='sulfuric-acid')
    tank=s.scan(a,8,{type='storage-tank'})[1].target; assert(s.inspect(a,tank).ports[1].direction=='both')]])
  assert(f.ore.destroy() and f.chest.destroy()); f.ore=ore(); f.chest=make('steel-chest',3.5,.5)
  run(f,[[for _,id in ipairs({iron,box}) do local ok,e=pcall(s.inspect,a,id); assert(not ok and e.code=='E_NOT_FOUND') end
    box=s.scan(a,8,{name='steel-chest'})[1].target; iron=s.scan(a,8,{type='resource'})[1].target]])
  f.chest.force='enemy'
  run(f,"local ok,e=pcall(s.inspectInventory,a,box,'cargo'); assert(not ok and e.code=='E_NOT_FOUND')")
  f.chest.force='player'
  local crowded={}
  for i=1,380 do crowded[i]=make('wooden-chest',-2.5,2.5) end
  run(f,"local ok,e=pcall(s.scan,a,8); assert(not ok and e.code=='E_LIMIT'); assert(#s.scan(a,8,{name='steel-chest'})==1)")
  for _,e in ipairs(crowded) do assert(e.destroy()) end
  log('TC_DRONE_LOCAL_OK')
end
M.setup=setup; M.evaluate=run; M.make=make
function M.on_tick(event)
  local f=storage.work
  if f.done then return end
  if f.frozen then
    if not loaded then return end
    run(f,"assert(s.inspect(a,iron).remaining==7 and s.inspect(a,box).name=='steel-chest')")
    cargo.reload(f,run)
    f.frozen=nil; f.producing=event.tick
  end
  if not f.start then setup(f) end
  scheduler.tick(event.tick)
  if f.producing then
    if cargo.production(f,run) then f.done=true; log('TC_COLD_OK drone local work') end
    assert(event.tick-f.producing<750,'production deadline')
    return
  end
  local t=event.tick-f.start
  if t==12 then survey(f)
  elseif t==14 then local_reads(f)
  elseif t>14 and cargo.tick(f,make,run) then
    f.frozen=true; game.server_save('tc03-snapshot'); log('TC_COLD_SNAPSHOT_REQUESTED drone local work')
  end
  assert(t<180,'cargo deadline')
end
return M
