-- Local two-client acceptance. Select the stranded unit, open the surviving
-- station, adopt it and close the chest. Reference navigation is host-driven.
local registry=require('scripts.registry')
local scheduler=require('scripts.scheduler')
local lifecycle=require('scripts.lifecycle')
local bays=require('scripts.drone-bays')
local orders=require('scripts.drone-orders')
local editor=require('scripts.ui.editor')
local help=require('scripts.ui.help')
local M={}
local function nop() end
function M.run()
  if remote.interfaces.freeplay then
    remote.call('freeplay','set_disable_crashsite',true); remote.call('freeplay','set_skip_intro',true)
  end
  local s=game.surfaces[1]; s.always_day=true
  s.request_to_generate_chunks({0,0},2); s.force_generate_chunk_requests()
  storage.join={}
end
function M.on_player_joined(event)
  local p=game.get_player(event.player_index)
  assert(p.teleport({0,p.index==1 and 0 or 2})); p.zoom=1.5
end
local function setup(f)
  local s=game.surfaces[1]
  for _,e in ipairs(s.find_entities_filtered{area={{-15,-15},{15,15}}}) do
    if e.valid and e.type~='character' then e.destroy() end
  end
  local tiles={}
  for x=-14,14 do for y=-14,14 do tiles[#tiles+1]={position={x,y},name='stone-path'} end end
  s.set_tiles(tiles,true)
  local function make(name,x,y)
    return assert(registry.by_entity(assert(s.create_entity{name=name,position={x,y},force='player',raise_built=true})))
  end
  local r=make('tc-drone-station',-3.5,.5)
  local old=make('tc-drone-station',3.5,.5)
  f.home=r; f.c=make('tc-computer-shell',-3.5,-3.5)
  assert(lifecycle.connector(f.c,'network','red').connect_to(lifecycle.connector(r,'network','red')))
  make('tc-drone-dock',3.5,-4.5)
  local p=game.get_player(1)
  assert(p.insert{name='tc-drone',count=3}==3)
  local function launch(rec,count)
    assert(not bays.register(rec,p,'normal'))
    local d=registry.get().fleet.drones[rec.bays[#rec.bays]]
    assert(bays.deploy(rec,d) and d.cargo.insert{name='coal',count=count}==count)
    orders.submit(nil,rec,nil,game.tick,nop,d.id,{op='move',position={x=rec.position.x,y=6.5}})
    return d
  end
  r.children.buffer.energy=0
  f.worker=launch(r,3); f.victim=launch(r,9); f.air=launch(old,13)
  f.air.fluid={name='water',amount=27,temperature=41}
  f.victim.fluid={name='water',amount=7,temperature=30}
  assert(f.victim.entity.die('enemy') and old.body.die('enemy'))
  assert(not f.air.station and not f.air.ticket and r.reserved==1)
  f.start=game.tick
end
local function reference(p,id,name)
  editor.open(p,id)
  local root=assert(p.gui.screen[editor.frame_name])
  local r=root.content.reference
  root.content.selected_tab_index=4; editor.on_tab{player_index=p.index,element=root.content,tick=game.tick}
  for i,t in ipairs(help.topics) do
    if t.id=='tutorial.'..name then
      r.topics.selected_index=i; editor.on_selection{player_index=p.index,element=r.topics,tick=game.tick}
      editor.resize(p)
      for _,e in ipairs(r.reference_text.children) do
        if e.read_only and e.text==help.tutorials[name].code then return end
      end
    end
  end
  error('Missing native example: '..name)
end
function M.on_tick(event)
  scheduler.tick(event.tick)
  local f=storage.join
  if f.done or #game.connected_players==0 then return end
  if not f.home then setup(f); return end
  local r=f.home
  if not f.ready and event.tick>f.start+5 then
    assert(#game.connected_players==1 and r.orders[f.worker.ticket].state=='waiting_power')
    f.ready=true; log('TC_JOIN_READY')
  end
  if not f.ready or #game.connected_players~=2 then return end
  if not f.funded then
    assert(r.orders[f.worker.ticket].state=='waiting_power' and #r.results==1)
    r.children.buffer.energy=200000; f.funded=event.tick
  end
  if not f.receipt and #r.results==2 then
    assert(r.results[1].status=='destroyed' and r.results[2].status=='completed')
    assert(r.children.buffer.energy==80000 and f.worker.cargo.get_item_count('coal')==3)
    f.receipt=event.tick; log('TC_JOIN_FLIGHT_OK')
  end
  if not f.receipt or not f.air.station or game.get_player(1).opened then return end
  assert(f.air.station==r.id and not f.air.ticket and f.air.cargo.get_item_count('coal')==13)
  assert(f.air.fluid.amount==27 and f.air.fluid.temperature==41 and #r.results==2)
  reference(game.get_player(1),f.c.id,'drone_mining')
  reference(game.get_player(2),f.c.id,'drone_construction')
  local report=helpers.table_to_json{tick=event.tick,funded=f.funded,results=r.results,bays=r.bays,fluid=f.air.fluid,
    coal=f.air.cargo.get_item_count('coal'),energy=r.children.buffer.energy}
  for i=0,2 do helpers.write_file('drone-receipt.json',report,false,i) end
  f.done=true; log('TC_JOIN_OK native adoption, both examples, two receipts')
end
return M
