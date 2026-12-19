local defs=require('scripts.device-definitions')
local scheduler=require('scripts.scheduler')
local data=require('scripts.runtime.data')
local limits=require('scripts.runtime.limits')
local warehouse=require('tests.drone_warehouse')
local bays=require('tests.drone_bays')
local peripheral=require('tests.drone_peripheral')
local notifications=require('tests.drone_notifications')
local registry=require('scripts.registry')
local M={}
local loaded=false
local function fleet_contract()
  local root=registry.get()
  assert(root.fleet and root.scheduler.due_work.drone,'missing new fleet or service lane')
  root.fleet=nil; root.scheduler.due_work.drone=nil
  assert(registry.retained()==root and root.fleet==nil and root.scheduler.due_work.drone==nil)
  registry.reconfigure()
  local fleet=assert(root.fleet,'missing upgraded fleet')
  local lane=root.scheduler.due_work.drone
  root.scheduler.due_work.drone=nil
  assert(not pcall(registry.retained) and not pcall(registry.reconfigure))
  root.scheduler.due_work.drone=lane
  assert(fleet.version==1 and not next(fleet.drones) and not next(fleet.units))
  local sequence=root.next_sequence
  for _,invalid in ipairs({false,{version=2,drones=fleet.drones,units=fleet.units},{version=1,drones={}},
      {version=1,drones=fleet.drones,units=fleet.drones}}) do
    root.fleet=invalid
    assert(not pcall(registry.retained) and not pcall(registry.reconfigure))
    assert(root.fleet==invalid and root.next_sequence==sequence)
  end
  root.fleet=fleet
  return fleet
end
local function check_unlocks(force,enabled)
  for _,name in ipairs({'tc-drone-station','tc-drone-dock','tc-drone'}) do
    assert(prototypes.item[name] and force.recipes[name].enabled==enabled,name)
  end
end
function M.run()
  local fleet=fleet_contract()
  local setting=prototypes.mod_setting['tc-drones-per-station']
  assert(setting.setting_type=='startup' and setting.default_value==10 and setting.minimum_value==1)
  assert(setting.maximum_value==256)
  assert(settings.startup[setting.name].value==10)
  -- The complete backlog must fit even after the last listener drops its notice.
  local results={}
  for i=1,setting.maximum_value do
    local id=string.format('%d',9007199254740991-i)
    results[i]={drone='d-'..id,ticket='t-'..id,index=1,status='destroyed',completed_tick=1,cycles=0,reason='invalid_target'}
  end
  assert(data.measure(results,nil,limits.peripheral_call_bytes).bytes<=limits.peripheral_call_bytes)
  local force=game.forces.player
  local tech=force.technologies['tc-programmable-drones']
  assert(not tech.researched and tech.prerequisites['tc-circuit-computers'] and tech.prerequisites.robotics)
  for _,prerequisite in pairs(tech.prerequisites) do prerequisite.researched=true end
  check_unlocks(force,false)
  tech.researched=true
  check_unlocks(force,true)
  check_unlocks(game.create_force('tc-drones-fresh'),false)
  local surface=game.surfaces[1]
  local crafts={}
  for i,def in ipairs(defs.drone_hardware) do
    local x=i*6
    local machine=assert(surface.create_entity{name='assembling-machine-3',position={x,0},force=force})
    machine.set_recipe(def.name)
    local input=machine.get_inventory(defines.inventory.crafter_input)
    for _,v in ipairs(def.ingredients) do assert(input.insert{name=v[1],count=v[2]}==v[2]) end
    crafts[def.name]=machine
  end
  assert(surface.create_entity{name='substation',position={12,4},force=force})
  local source=assert(surface.create_entity{name='electric-energy-interface',position={15,4},force=force})
  source.power_production=1000000; source.power_usage=0
  storage.drone_test={crafts=crafts,start=game.tick,fleet=fleet,drones=fleet.drones,units=fleet.units}
end
local function retained()
  local f=storage.drone_test
  local fleet=registry.get().fleet
  assert(fleet==f.fleet and fleet.drones==f.drones and fleet.units==f.units)
end
function M.on_load()
  retained()
  loaded=storage.drone_test.frozen
end
function M.on_configuration_changed()
  retained()
  check_unlocks(game.forces.player,true)
  check_unlocks(game.forces['tc-drones-fresh'],false)
  assert(settings.startup['tc-drones-per-station'].value==3)
  storage.drone_test.upgraded=true
end
function M.on_tick(event)
  local f=storage.drone_test
  if f.frozen then
    if not loaded then return end
    loaded=false
    assert(f.notified and #registry.get().fleet.listeners==0)
    warehouse.reload(f)
    peripheral.reload(f)
    bays.reload(f,peripheral.replaced)
    if f.upgraded then log('TC_UPGRADE_OK drone unlocks and capacity 3')
    else check_unlocks(game.forces.player,false); log('TC_COLD_OK no unlock writes') end
    return
  end
  if event.tick==f.start+1 then
    warehouse.setup(f,game.surfaces[1])
    bays.setup(f,game.surfaces[1])
    peripheral.setup(f,game.surfaces[1])
    local root=registry.get()
    root.fleet=nil
    assert(not pcall(registry.reconfigure) and root.fleet==nil,'missing fleet with existing hardware')
    root.fleet=f.fleet
  end
  scheduler.tick(event.tick)
  warehouse.tick(f,event.tick)
  peripheral.tick(f,event.tick)
  notifications.tick(f,event.tick)
  assert(event.tick-f.start<240,'drone crafting deadline')
  for name,machine in pairs(f.crafts) do
    if machine.products_finished==0 then return end
    assert(machine.products_finished==1 and machine.get_inventory(defines.inventory.crafter_input).is_empty())
    assert(machine.get_inventory(defines.inventory.crafter_output).get_item_count(name)==1)
  end
  for name in pairs(f.crafts) do game.forces.player.recipes[name].enabled=false end
  f.frozen=true
  game.server_save('tc03-snapshot'); log('TC_COLD_SNAPSHOT_REQUESTED drone crafting')
end
return M
