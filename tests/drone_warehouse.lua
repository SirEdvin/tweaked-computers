local registry=require('scripts.registry')
local lifecycle=require('scripts.lifecycle')
local M={}
local function make(s,name,x,y)
  return assert(s.create_entity{name=name,force='player',position={x,y},raise_built=true},name)
end
local function placed(s,name,x,y)
  local b=make(s,name,x,y)
  local r=assert(registry.by_entity(b))
  assert(lifecycle.build(b)==r and lifecycle.available(r) and b.operable and not b.minable)
  assert(#b.get_inventory(defines.inventory.chest)==96 and r.children.tank.get_fluid_capacity(1)==25000)
  for role,h in pairs(r.children) do
    local owner,key=registry.by_entity(h)
    assert(owner==r and key==role and not h.destructible and not h.operable and not h.prototype.selectable_in_game)
    assert(h.prototype.get_max_circuit_wire_distance()==0)
  end
  if r.kind=='drone_station' then
    assert(r.children.buffer.electric_buffer_size==10000000 and r.children.buffer.energy==0)
    assert(not b.get_control_behavior().read_contents and not b.get_control_behavior().read_empty_slots)
    for _,wire in ipairs{'red','green'} do assert(lifecycle.connector(r,'network',wire).owner==b) end
  else
    assert(not r.children.buffer and b.prototype.get_max_circuit_wire_distance()==0)
    assert(not lifecycle.connector(r,'network','red'))
  end
  return r
end
function M.setup(f,s)
  -- Refuse the second helper after allocating a real native buffer.
  local before,buffer=registry.get().retained_count
  local fake={name='tc-drone-station',valid=true,unit_number=-1,position={-12.5,10.5},direction=0,
    force=game.forces.player,type='container',surface={create_entity=function(spec)
      if spec.name=='tc-drone-buffer' then buffer=assert(s.create_entity(spec)); return buffer end
    end}}
  assert(not lifecycle.build(fake) and buffer and not buffer.valid and registry.get().retained_count==before)
  local other=game.create_surface('drone-disposal')
  other.request_to_generate_chunks({0,0},1); other.force_generate_chunk_requests()
  f.removed=placed(other,'tc-drone-station',0.5,0.5)
  assert(game.delete_surface(other))
  f.buildings={}
  for i,name in ipairs{'tc-drone-station','tc-drone-dock'} do
    local x=-6.5-i*8
    local rec=placed(s,name,x,0.5)
    local body,tank=rec.body,rec.children.tank
    local pipe=make(s,'pipe',x,-1.5)
    assert(pipe.get_fluid_segment_id(1)==tank.get_fluid_segment_id(1))
    assert(body.insert{name='iron-plate',count=13}==13 and tank.insert_fluid{name='water',amount=1100,temperature=45}==1100)
    local dest=assert(body.clone{position={x,8.5},surface=s,force='player'})
    local clone=assert(registry.by_entity(dest))
    assert(clone.id~=rec.id and dest.get_inventory(defines.inventory.chest).is_empty() and not clone.children.tank.get_fluid(1))
    for _,child in pairs(rec.children) do
      local copy=child.clone{position={x,14.5},surface=s,force='player'}
      assert(not copy or not copy.valid)
    end
    assert(dest.destroy{raise_destroy=true} and not registry.record(clone.id) and not clone.children.tank.valid)
    assert(not body.order_deconstruction('player'))
    f.buildings[i]={rec=rec,pipe=pipe}
  end
end
local function verify(w)
  local r=w.rec; local tank=r.children.tank
  assert(registry.record(r.id)==r and lifecycle.available(r) and r.body.get_item_count('iron-plate')==13)
  assert(tank.direction==r.body.direction and (tank.get_fluid_segment_id(1)==w.pipe.get_fluid_segment_id(1))==(r.direction==0))
  local a,b=tank.get_fluid(1),w.pipe.get_fluid(1)
  assert(math.abs((a and a.amount or 0)+(b and b.amount or 0)-1100)<0.001)
  assert(a and a.temperature==45 and (not b or b.temperature==45))
end
function M.tick(f,tick)
  local age=tick-f.start
  if age>0 and age<=80 and age%20==0 then
    for _,w in ipairs(f.buildings) do
      verify(w)
      local b=w.rec.body; local old=b.direction
      assert(b.rotate()); lifecycle.on_rotated{entity=b,previous_direction=old}
      assert(w.rec.direction==(old+4)%16); verify(w)
    end
  end
end
function M.reload(f)
  assert(not registry.record(f.removed.id) and not f.removed.body.valid and not f.removed.children.tank.valid)
  for _,w in ipairs(f.buildings) do
    verify(w)
    local r=w.rec; local b,tank=r.body,r.children.tank
    local s=b.surface; local name=b.name; local p=b.position
    local actor=make(s,'character',p.x,p.y+2)
    assert(not actor.mine_entity(b,false) and lifecycle.pickup_warehouse(r,actor)=='items')
    assert(b.remove_item{name='iron-plate',count=13}==13)
    assert(lifecycle.pickup_warehouse(r,actor)=='fluid' and not b.minable)
    assert(tank.remove_fluid_segment_fluid(1,1100).amount==1100)
    assert(not lifecycle.pickup_warehouse(r,actor) and not b.valid and actor.get_item_count(name)==1)
    assert(not registry.record(r.id) and not tank.valid and w.pipe.valid and not w.pipe.get_fluid(1))
    actor.destroy()
    local next_rec=placed(s,name,p.x,p.y)
    assert(next_rec.id~=r.id and next_rec.body.insert{name='copper-plate',count=17}==17)
    assert(next_rec.body.die('enemy') and not registry.record(next_rec.id))
    local count=0
    for _,drop in ipairs(s.find_entities_filtered{position=p,radius=4,type='item-entity'}) do
      if drop.stack.name=='copper-plate' then count=count+drop.stack.count end
    end
    assert(count==17 and not next_rec.children.tank.valid)
    assert(s.count_entities_filtered{position=p,radius=4,name={'tc-drone-buffer','tc-drone-tank'}}==0)
  end
  log('TC_DRONE_WAREHOUSE_OK')
end
return M
