-- The first server keeps playing after the snapshot. Compare both continuations.
local registry=require('scripts.registry')
local scheduler=require('scripts.scheduler')
local bays=require('scripts.drone-bays')
local orders=require('scripts.drone-orders')
local targets=require('scripts.drone-targets')
local M={}
local loaded=false
local function nop() end
function M.run()
  game.speed=8
  local s=game.create_surface('resume',{width=4096,height=512,seed=1,no_enemies_mode=true})
  s.request_to_generate_chunks({1040,16},0)
  storage.resume={surface=s}
end
function M.on_load() loaded=storage.resume.saved end
local function submit(f,i,c)
  local ticket=orders.submit(nil,f.r,nil,game.tick,nop,f.workers[i].id,c)
  return f.r.orders[ticket]
end
local function setup(f)
  local s=f.surface
  for _,e in ipairs(s.find_entities_filtered{area={{1032,8},{1049,25}}}) do e.destroy() end
  s.set_tiles({{name='stone-path',position={1044,16}}},true)
  local body=assert(s.create_entity{name='tc-drone-station',position={1040.5,16.5},force='player',raise_built=true})
  f.r=assert(registry.by_entity(body)); f.r.children.buffer.energy=3000000
  local actor=assert(s.create_entity{name='character',position={1040.5,19},force='player'})
  assert(actor.get_main_inventory().insert{name='tc-drone',count=5}==5)
  f.workers={}
  for i=1,5 do
    local why,d=bays.register(f.r,actor,'normal'); assert(not why and bays.deploy(f.r,d))
    f.workers[i]=d
  end
  f.ore=assert(s.create_entity{name='iron-ore',position={1036.5,16.5},amount=2})
  f.flight=submit(f,1,{op='move',position={x=1040.5,y=29.5}})
  f.mine=submit(f,2,{op='mine',target=targets.id(f.ore),until_condition=1})
  f.old=submit(f,3,{op='move',position={x=1040.5,y=16.5}})
  assert(f.workers[5].cargo.insert{name='steel-chest',count=2}==2)
  f.start=game.tick
end
function M.on_tick(event)
  local f=storage.resume
  if f.done then return end
  scheduler.tick(event.tick)
  if not f.start then
    if f.surface.is_chunk_generated({32,0}) then setup(f) end
    return
  end
  local t=event.tick-f.start
  if t==12 then
    f.frontier=submit(f,4,{op='move',position={x=1064.5,y=16.5}})
  elseif t==13 then
    assert(f.flight.leg and f.workers[1].entity.position.y>16.5 and f.mine.remaining>0)
    assert(f.old.result.status=='completed' and f.frontier.chunk and not f.surface.is_chunk_generated({33,0}))
    f.place=submit(f,5,{op='place',position={x=1044.5,y=16.5},direction='north',item={name='steel-chest'}})
    f.saved=true; f.trace={}; game.server_save('tc03-snapshot')
  elseif t>13 then
    local d=f.workers
    f.trace[#f.trace+1]={t,d[1].entity.position.y,d[4].entity.position.x,f.frontier.state,
      f.mine.remaining or 0,f.ore.amount,d[2].cargo.get_item_count('iron-ore'),d[5].cargo.get_item_count('steel-chest'),
      f.place.result.placed or false,f.r.children.buffer.energy,#f.r.results}
    if #f.r.results==5 then
      for _,r in ipairs(f.r.results) do assert(r.status=='completed',serpent.line(r)) end
      assert(f.r.results[1]==f.old.result and f.place.result.completed_tick==f.start+14)
      assert(f.place.result.placed and f.surface.count_entities_filtered{name='steel-chest'}==1)
      assert(f.mine.result.cycles==1 and f.ore.amount==1 and d[2].cargo.get_item_count('iron-ore')==1)
      assert(d[5].cargo.get_item_count('steel-chest')==1 and f.r.children.buffer.energy==1890000)
      assert(not registry.maintenance_next('drone') and not next(registry.get().fleet.requests))
      helpers.write_file(loaded and 'resumed.json' or 'continuous.json',helpers.table_to_json{trace=f.trace,results=f.r.results},false,0)
      f.done=true; log(loaded and 'TC_COLD_OK drone trajectory' or 'TC_COLD_SNAPSHOT_REQUESTED continuous trajectory')
    end
    assert(t<1200,'unfinished drone trajectory')
  end
end
return M
