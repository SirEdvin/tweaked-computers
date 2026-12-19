local registry=require('scripts.registry')
local cargo=require('scripts.drone-cargo')
local targets=require('scripts.drone-targets')
local M={}
local function short_transfer(f)
  local tank=f.tank
  local before=tank.get_fluid_segment_fluid(1)
  local original=targets.tank
  local short={remove_fluid=function(i,n) return tank.remove_fluid(i,n/2) end}
  targets.tank=function(e)
    assert(e==tank)
    return setmetatable(short,{__index=function(_,k) return tank[k] end})
  end
  local why=cargo.transfer(f.r,f.d,{op='loadFluid',target=targets.id(tank),port=1,name='water',amount=100},function() end)
  targets.tank=original
  local after=tank.get_fluid_segment_fluid(1)
  assert(why=='engine' and not f.d.fluid and not registry.get().fleet.blocked)
  assert(before.amount==after.amount and before.temperature==after.temperature and before.name==after.name)
  log('TC_DRONE_ROLLBACK_OK injected short withdrawal, native tank and pipe')
end
local function inventory(e) return e.get_inventory(defines.inventory.chest) end
local function seed(f,make,run)
  local force=f.r.body.force
  f.logistic=make('passive-provider-chest',-3.5,-3.5)
  f.belt=make('transport-belt',3.5,-3.5)
  f.r.body.surface.set_tiles({{name='water',position={3,-5}}},true)
  f.furnace=make('stone-furnace',5,-2); f.furnace.disabled_by_script=true
  f.chemical=make('chemical-plant',-5.5,-3.5); f.chemical.set_recipe('sulfuric-acid')
  f.refinery=make('oil-refinery',.5,6.5); f.refinery.set_recipe('advanced-oil-processing')
  f.pipe=make('pipe',-5.5,2.5)
  assert(f.pipe.get_fluid_segment_id(1)==f.tank.get_fluid_segment_id(1))
  assert(f.tank.add_fluid(1,{name='water',amount=2400,temperature=60})==2400)
  short_transfer(f)
  assert(f.r.children.tank.add_fluid(1,{name='water',amount=400,temperature=30})==400)
  local inv=inventory(f.chest)
  assert(inv.insert{name='coal',count=81}==81)
  assert(inv[3].set_stack{name='tc-monitor',count=4,quality=f.b.quality}); inv[3].tags={sample=13}; inv[3].label='cargo'
  if prototypes.item.yumako then
    assert(inv[4].set_stack{name='yumako',count=5}); inv[4].spoil_tick=game.tick+6000; f.spoil=inv[4].spoil_tick
  end
  for _,v in ipairs{{'electronic-circuit',20},{'advanced-circuit',2},{'speed-module',2},{'iron-ore',3}} do
    assert(f.r.body.insert{name=v[1],count=v[2]}==v[2])
  end
  force.technologies['worker-robots-storage-1'].researched=true
  f.machine.get_or_create_control_behavior().circuit_read_ingredients=true
  f.machine.recipe_locked=true
  force.recipes['processing-unit'].enabled=false
  if prototypes.quality.rare then force.technologies['quality-module'].researched=true end
  force.technologies['worker-robots-speed-1'].researched=true
  assert(force.worker_robots_storage_bonus==1 and force.worker_robots_speed_modifier>0)
  f.paid=f.r.children.buffer.energy
  run(f,[[local v=s.getDrone(a); local w=s.getDrone(b); assert(v.slots==20 and v.tank_capacity==1250 and v.flight_speed>.25)
    q=w.quality; if q~='normal' then assert(w.slots>v.slots and w.tank_capacity>v.tank_capacity and w.flight_speed>v.flight_speed) end
    provider=s.scan(a,8,{name='passive-provider-chest'})[1].target
    oven=s.scan(a,8,{name='stone-furnace'})[1].target
    chem=s.scan(a,8,{name='chemical-plant'})[1].target
    oil=s.scan(a,8,{name='oil-refinery'})[1].target
    local function port(id,name) for _,v in ipairs(s.inspect(a,id).ports) do if v.filter==name then return v.index end end end
    acid=assert(port(chem,'sulfuric-acid')); water=assert(port(oil,'water')); crude=assert(port(oil,'crude-oil')); assert(water~=crude)
    local ok,e=pcall(s.submit,a,{{op='take',target=box,store='cargo',item={name='coal'},count=2},{op='loadFluid',target=tank,name='water',amount=0,port=1}})
    assert(not ok and e.code=='E_RANGE' and not s.getDrone(a).ticket)
    other=s.submit(b,{op='loadFluid',target=home,port=1,name='water',amount=100})]])
  assert(f.chemical.add_fluid(f.chemical.fluids_count,{name='sulfuric-acid',amount=40})==40)
end
local function verify(f)
  local inv=inventory(f.chest)
  assert(inv.get_item_count('coal')==11 and f.d.cargo.get_item_count('coal')==0)
  assert(inventory(f.logistic).get_item_count('coal')==65 and f.furnace.get_fuel_inventory().get_item_count('coal')==5)
  assert(f.furnace.get_inventory(defines.inventory.crafter_input).get_item_count('iron-ore')==3)
  assert(inv[3].count==1 and inv[3].tags.sample==13)
  local stack=inventory(f.dock).find_item_stack{name='tc-monitor',quality=f.b.quality}
  assert(stack.count==2 and stack.tags.sample==13 and stack.label=='cargo')
  local ground=f.r.body.surface.find_entities_filtered{type='item-entity',position={3.5,-1.5},radius=1}
  assert(#ground==1 and ground[1].position.x==3.5 and ground[1].position.y==-1.5)
  local dropped=ground[1].stack
  assert(dropped.name=='tc-monitor' and dropped.count==1 and dropped.quality.name==f.b.quality)
  assert(dropped.tags.sample==13 and dropped.label=='cargo')
  for i=1,f.belt.get_max_transport_line_index() do assert(#f.belt.get_transport_line(i)==0) end
  if f.spoil then assert(inv[4].count==2 and inventory(f.dock).find_item_stack('yumako').spoil_tick==f.spoil) end
  local input=f.machine.get_inventory(defines.inventory.crafter_input)
  assert(input.get_item_count('electronic-circuit')==20 and input.get_item_count('advanced-circuit')==2)
  assert(f.machine.get_module_inventory().get_item_count('speed-module')==1 and f.d.cargo.get_item_count('speed-module')==1)
  assert(f.machine.get_fluid(1).amount==5 and f.machine.get_fluid(1).name=='sulfuric-acid')
  assert(f.chemical.get_fluid_count('sulfuric-acid')==35 and f.refinery.get_fluid_count('water')==10)
  assert(f.refinery.get_fluid_count('crude-oil')==0)
  local water=registry.by_entity(f.dock).children.tank.get_fluid(1)
  assert(water.amount==1190 and math.abs(water.temperature-55)<.001,serpent.line(water))
  assert(math.abs(f.tank.get_fluid_segment_fluid(1).amount-1400)<.0001 and f.tank.get_fluid(1).temperature==60)
  assert(f.r.children.tank.get_fluid(1).amount==100 and not f.d.fluid and f.b.fluid.amount==100 and f.b.fluid.temperature==30)
  assert(not registry.get().fleet.blocked and f.r.children.buffer.energy==f.paid-10000*f.effects)
end
local function commands(f)
  local cases={}
  local function add(cmd,failure,check) cases[#cases+1]={cmd=cmd,failure=failure,check=check} end
  local function item(op,target,store,name,count,why,check)
    add(string.format("{op='%s',target=%s,store='%s',item={name='%s',quality=%s},count=%d}",op,target,store,name,name=='tc-monitor' and 'q' or 'nil',count),why,check)
  end
  local function fluid(op,target,port,name,n,why,check)
    add(string.format("{op='%s',target=%s,port=%s,name='%s',amount=%d}",op,target,port,name,n),why,check)
  end
  local clear="{op='setRecipe',target=asm}"
  local select_recipe="{op='setRecipe',target=asm,recipe='processing-unit'}"
  add(clear,'blocked',function() f.machine.recipe_locked=false end)
  add(clear,nil,function() assert(not f.machine.get_recipe()) end)
  add(select_recipe,'incompatible',function() f.machine.force.recipes['processing-unit'].enabled=true end)
  if f.b.quality~='normal' then
    add("{op='setRecipe',target=asm,recipe='iron-gear-wheel',quality=q}",nil,function()
      local recipe,q=f.machine.get_recipe(); assert(recipe.name=='iron-gear-wheel' and q.name==f.b.quality)
    end)
  end
  add(select_recipe,nil,function()
    assert(f.machine.get_recipe().name=='processing-unit' and f.machine.get_control_behavior().circuit_read_ingredients)
    assert(f.machine.add_fluid(1,{name='sulfuric-acid',amount=1})==1)
  end)
  add(clear,'blocked',function() assert(f.machine.clear_fluid(1).amount==1) end)
  item('take','box','cargo','coal',70,nil,function()
    assert(#f.d.cargo==20 and f.d.cargo[1].count==50 and f.d.cargo[2].count==20)
    assert(f.d.cargo[20].swap_stack(f.d.cargo[2]))
    inventory(f.logistic).set_bar(2)
  end)
  item('put','provider','cargo','coal',65,'full',function()
    assert(inventory(f.logistic).is_empty() and f.d.cargo.get_item_count('coal')==70)
    inventory(f.logistic).set_bar()
  end)
  fluid('loadFluid','tank',1,'water',1000)
  fluid('loadFluid','home',1,'water',200,nil,function()
    assert(f.d.fluid.temperature==55 and f.d.fluid.amount==1200 and f.b.fluid.amount==100)
    f.r.body.force.technologies['worker-robots-storage-1'].researched=false
  end)
  fluid('loadFluid','home',1,'water',1,'full',function()
    assert(f.d.fluid.amount==1200 and f.d.cargo[20].count==20)
  end)
  item('take','box','cargo','coal',1,'full')
  item('put','provider','cargo','coal',65,nil,function() assert(#f.d.cargo==20 and f.d.cargo[20].count==5) end)
  item('put','oven','fuel','coal',5,nil,function() assert(#f.d.cargo==16) end)
  item('take','box','cargo','coal',12,'missing_stock')
  local function drop(x,y,why,check)
    add(string.format("{op='drop',item={name='tc-monitor',quality=q},position={x=%g,y=%g}}",x,y),why,check)
  end
  drop(3.5,-1.5,'missing_stock')
  item('take','box','cargo','tc-monitor',3)
  drop(9,0,'out_of_reach')
  drop(3.5,.5,'blocked')
  drop(3.5,-4.5,'blocked')
  drop(3.5,-3.5,'blocked')
  drop(3.05,-3.5,'blocked')
  drop(3.5,-1.5)
  drop(3.5,-1.5,'blocked',function() assert(f.d.cargo.find_item_stack{name='tc-monitor',quality=f.b.quality}.count==2) end)
  item('put','dock','cargo','tc-monitor',2)
  if f.spoil then item('take','box','cargo','yumako',3); item('put','dock','cargo','yumako',3) end
  item('take','home','cargo','iron-ore',3)
  item('put','asm','modules','iron-ore',1,'incompatible')
  item('put','asm','input','iron-ore',3,'incompatible')
  item('put','oven','input','iron-ore',3)
  item('take','home','cargo','speed-module',2)
  item('put','asm','modules','speed-module',2)
  add(clear,'blocked')
  item('take','asm','modules','speed-module',1)
  for _,v in ipairs{{'electronic-circuit',20},{'advanced-circuit',2}} do
    item('take','home','cargo',v[1],v[2]); item('put','asm','input',v[1],v[2])
  end
  fluid('unloadFluid','oil','crude','water',10,'incompatible')
  fluid('unloadFluid','oil','water','water',10)
  fluid('unloadFluid','dock',1,'water',1190)
  fluid('loadFluid','chem','acid','sulfuric-acid',5)
  fluid('unloadFluid','asm',2,'sulfuric-acid',5,'incompatible')
  fluid('unloadFluid','asm',1,'sulfuric-acid',5)
  fluid('loadFluid','asm',1,'sulfuric-acid',5,'incompatible')
  add(clear,'blocked')
  return cases
end
function M.tick(f,make,run)
  if not f.step then seed(f,make,run); f.step=0; f.effects=1 end
  local cases=commands(f)
  if f.step>0 then
    local case=cases[f.step]; local result=f.r.orders[f.d.ticket].result
    if not result.status then return end
    assert(result.status==(case.failure and 'failed' or 'completed') and result.reason==case.failure,case.cmd..' '..serpent.line(result))
    if not case.failure then f.effects=f.effects+1 end
    if case.check then case.check() end
    run(f,'assert(s.acknowledge(job))')
  end
  f.step=f.step+1
  local case=cases[f.step]
  if case then run(f,'job=s.submit(a,'..case.cmd..')'); return end
  verify(f); log('TC_DRONE_CARGO_OK '..#cases..' cases, '..f.effects..' paid including neighbor')
  return true
end
function M.reload(f,run)
  verify(f)
  run(f,"assert(s.getDrone(b).fluid.amount==100 and s.getDrone(a).slots==16 and s.acknowledge(other))")
  run(f,[[job=s.submit(a,{op='loadFluid',target=home,port=1,name='water',amount=100})
    other=s.submit(b,{op='loadFluid',target=home,port=1,name='water',amount=100})]])
  assert(f.r.children.tank.remove_fluid(1,1).amount==1)
end
function M.production(f,run)
  local m=f.machine
  m.energy=1000000
  if game.tick==f.producing then return end
  if not f.race then
    run(f,[[for _,id in ipairs({job,other}) do assert(s.getResults(id)[1].reason=='missing_stock' and s.acknowledge(id)) end
      assert(not s.getDrone(a).fluid and s.getDrone(b).fluid.amount==100)
      job=s.submit(a,{op='take',target=box,store='cargo',item={name='coal'},count=11})]])
    assert(f.chest.remove_item{name='coal',count=1}==1 and f.r.children.tank.get_fluid(1).amount==99)
    f.race=true
  elseif not f.stock then
    run(f,"assert(s.getResults(job)[1].reason=='missing_stock' and s.acknowledge(job))")
    assert(f.chest.get_item_count('coal')==10 and f.d.cargo.get_item_count('coal')==0)
    f.stock=true
  elseif not f.busy and m.crafting_progress>0 then
    run(f,"assert(s.inspect(a,asm).crafting); job=s.submit(a,{op='setRecipe',target=asm})")
    f.busy=m.crafting_progress
  elseif f.busy and not f.checked then
    run(f,"assert(s.getResults(job)[1].reason=='blocked' and s.acknowledge(job))")
    assert(m.crafting_progress>=f.busy and m.get_recipe().name=='processing-unit')
    f.checked=true
  elseif f.checked and m.products_finished==1 and not f.collect then
    run(f,[[assert(s.inspectInventory(a,asm,'output')[1].count==1)
      job=s.submit(a,{{op='take',target=asm,store='output',item={name='processing-unit'},count=1},
        {op='put',target=home,store='cargo',item={name='processing-unit'},count=1}})]])
    f.collect=true
  elseif f.collect and f.r.orders[f.d.ticket].result.status then
    run(f,"assert(s.getResults(job)[1].status=='completed' and s.acknowledge(job))")
    assert(m.get_output_inventory().is_empty() and m.get_inventory(defines.inventory.crafter_input).is_empty())
    assert(m.get_fluid_count()==0 and m.get_control_behavior().circuit_read_ingredients)
    assert(f.d.cargo.get_item_count('processing-unit')==0 and f.r.body.get_item_count('processing-unit')==1)
    log('TC_DRONE_FACTORY_OK races refused, powered craft, direct output, circuit unchanged')
    return true
  end
end
return M
