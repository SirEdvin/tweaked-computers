local M={}
local event=defines.events.script_raised_built
local original=assert(script.get_event_handler(event))
script.on_event(event,function(ev)
  original(ev)
  local f=storage.field
  if f and f.build and ev.entity.name=='assembling-machine-3' then
    f.builds=f.builds+1; f.placed=ev.entity
    local result=f.r.orders[f.d.ticket].result
    assert(f.d.cargo.get_item_count(f.item)==1 and result.placed,
      serpent.line{item=f.item,cargo=f.d.cargo.get_contents(),result=result,entity=ev.entity.quality.name})
  end
end)
local place="job=s.submit(a,{op='place',item=build,position={x=-4.5,y=-4.5},direction='north'})"
function M.tick(f,run,receipt)
  local t=game.tick-f.build
  local s,inv=game.surfaces[1],f.d.cargo
  if t==0 then
    f.builds=0; f.item={name='assembling-machine-3',quality=f.b.quality}
    inv.clear(); assert(inv.insert{name=f.item.name,quality=f.item.quality,count=2}==2)
    f.ghost=assert(s.create_entity{name='entity-ghost',inner_name=f.item.name,position={-4.5,-4.5},force='player'})
    f.tree=assert(s.create_entity{name='tree-01',position={4.5,-3.5},force='neutral'})
    f.rock=assert(s.create_entity{name='big-rock',position={.5,6.5},force='neutral'})
    f.before=f.r.children.buffer.energy
    run(f,[[build={name='assembling-machine-3',quality=s.getDrone(b).quality}
      local ok,e=pcall(s.submit,a,{op='place',item=build,position={x=-4.5,y=-4.5},direction='up'})
      assert(not ok and e.code=='E_ARGUMENT'); job=s.submit(a,{op='place',item=build,position={x=24.5,y=.5},direction='east'})]])
  elseif t==1 then
    receipt(f,'out_of_reach'); run(f,place)
  elseif t==2 then
    receipt(f,'blocked'); assert(f.ghost.valid and f.ghost.destroy() and inv.get_item_count(f.item)==2 and f.builds==0)
    run(f,place)
  elseif t==3 then
    local result=f.r.orders[f.d.ticket].result
    assert(f.builds==1 and f.placed.direction==defines.direction.north and f.placed.quality.name==f.item.quality,serpent.line(result))
    run(f,[[new=s.getResults(job)[1].placed; assert(s.inspect(a,new).quality==build.quality)]])
    receipt(f); run(f,place)
  elseif t==4 then
    receipt(f,'blocked'); assert(f.builds==1 and inv.get_item_count(f.item)==1)
    run(f,"job=s.submit(a,{op='remove',target=home})")
  elseif t==5 then
    receipt(f,'blocked'); f.placed.minable_flag=false
    run(f,"job=s.submit(a,{op='remove',target=new})")
  elseif t==6 then
    receipt(f,'blocked'); f.placed.minable_flag=true
    run(f,"job=s.submit(a,{op='remove',target=new})")
  elseif t==7 then
    receipt(f); assert(not f.placed.valid and inv.get_item_count(f.item)==2)
    run(f,[[tree=s.scan(a,8,{name='tree-01'})[1].target; rock=s.scan(a,8,{name='big-rock'})[1].target
      job=s.submit(a,{{op='remove',target=tree},{op='remove',target=rock}})]])
  elseif t==9 then
    receipt(f); assert(not f.tree.valid and not f.rock.valid and inv.get_item_count('wood')==4 and inv.get_item_count('stone')==20)
    for i=4,#inv do assert(inv[i].set_stack{name='stone',count=50}) end
    run(f,"box=s.scan(a,8,{name='steel-chest'})[1].target; job=s.submit(a,{op='remove',target=box})")
  elseif t==10 then
    receipt(f,'full'); assert(f.chest.valid and f.chest.get_item_count('coal')==61)
    for i=4,#inv do inv[i].clear() end
    run(f,"job=s.submit(a,{op='remove',target=box})")
  elseif t==11 then
    receipt(f); assert(not f.chest.valid and inv.get_item_count('coal')==61 and inv.get_item_count('steel-chest')==1)
    assert(s.count_entities_filtered{position={.5,.5},radius=10,type='item-entity'}==0)
    assert(f.before-f.r.children.buffer.energy==50000 and f.builds==1 and f.enemy.valid)
    assert(inv.insert{name='transport-belt',count=1}==1)
    run(f,"job=s.submit(a,{op='place',item={name='transport-belt'},position={x=-4.5,y=-4.5},direction='east'})")
  elseif t==12 then
    receipt(f); assert(s.find_entity('transport-belt',{-4.5,-4.5}).direction==defines.direction.east)
    log('TC_DRONE_CONSTRUCTION_OK quality, orientation, single event, ghost, rock, tree, loaded chest')
    return true
  end
end
return M
