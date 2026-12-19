local defs=require('scripts.device-definitions')
local art=require('assets.sprites')
local effects={}
for _,def in ipairs(defs.drone_hardware) do
  local device=art.devices[def.kind]
  local ingredients={}
  for _,v in ipairs(def.ingredients) do ingredients[#ingredients+1]={type='item',name=v[1],amount=v[2]} end
  data:extend{
    {type='item',name=def.name,icon=device and device.icon or art.drone_icon,icon_size=64,
      subgroup='circuit-network',order='z[tc]-'..def.name,stack_size=50},
    {type='recipe',name=def.name,enabled=false,energy_required=2,ingredients=ingredients,
      results={{type='item',name=def.name,amount=1}},auto_recycle=false}}
  effects[#effects+1]={type='unlock-recipe',recipe=def.name}
  if def.kind then
    local body=table.deepcopy(data.raw.container['steel-chest'])
    body.name=def.name; body.icon=data.raw.item[def.name].icon
    body.minable={mining_time=0.3,result=def.name}
    body.flags={'placeable-player','player-creation','not-deconstructable'}
    body.fast_replaceable_group=nil; body.next_upgrade=nil; body.allow_copy_paste=false
    body.inventory_size=96; body.direction_count=4
    body.picture={}
    for _,direction in ipairs({'north','east','south','west'}) do
      local image=device[direction]
      body.picture[direction]={layers={table.deepcopy(image.shadow),table.deepcopy(image.body)}}
    end
    body.collision_box={{-1.3,-1.3},{1.3,1.3}}; body.selection_box={{-1.5,-1.5},{1.5,1.5}}
    if def.kind=='drone_dock' then
      body.circuit_connector=nil; body.circuit_wire_max_distance=nil
    else
      body.circuit_connector={}
      for i,points in ipairs(defs.points(def.kind,'network',false)) do
        body.circuit_connector[i]={points=points}
      end
    end
    data.raw.item[def.name].place_result=def.name
    data:extend{body}
  end
end
local function helper(kind,role)
  local e=table.deepcopy(data.raw[kind][kind])
  e.name='tc-drone-'..role
  e.flags={'placeable-off-grid','not-deconstructable','not-blueprintable','not-upgradable','hide-alt-info'}
  e.selectable_in_game=false; e.hidden=true; e.hidden_in_factoriopedia=true; e.allow_copy_paste=false
  e.minable=nil; e.corpse=nil; e.dying_explosion=nil; e.fast_replaceable_group=nil; e.next_upgrade=nil
  e.circuit_connector=nil; e.circuit_wire_max_distance=nil; e.collision_mask={layers={}}
  return e
end
local tank=helper('storage-tank','tank')
tank.two_direction_only=false; tank.pictures=nil; tank.show_fluid_icon=false
tank.fluid_box.pipe_connections={{direction=defines.direction.north,position={0,-1}}}
local buffer=helper('electric-energy-interface','buffer')
buffer.energy_source={type='electric',buffer_capacity='10MJ',usage_priority='secondary-input',input_flow_limit='5MW',output_flow_limit='0W'}
buffer.energy_production='0W'; buffer.energy_usage='0W'; buffer.picture=nil; buffer.gui_mode='none'
data:extend{tank,buffer}
-- A commandable unit, not a logistics robot. The station owns all movement.
local worker=table.deepcopy(data.raw.unit['small-biter'])
worker.name='tc-drone'; worker.icon=art.drone_icon
worker.flags={'placeable-player','placeable-off-grid','not-repairable'}
worker.collision_mask={layers={}}; worker.selection_box={{-.46,-1.9},{.46,-.75}}
worker.max_health=100; worker.healing_per_tick=0; worker.is_military_target=true
worker.affected_by_tiles=false; worker.has_belt_immunity=true; worker.can_open_gates=false
worker.movement_speed=.25; worker.radar_range=2; worker.render_layer='air-object'
local air,shadow=table.deepcopy(art.drone_body),table.deepcopy(art.drone_shadow)
for _,layer in ipairs{air,shadow} do
  layer.direction_count=8; layer.line_length=8; layer.frame_count=1
end
air.shift={0,-1.1}; shadow.shift={1.1,.3}; shadow.draw_as_shadow=true
worker.run_animation={layers={air,shadow}}
worker.vision_distance=0; worker.min_pursue_time=0; worker.max_pursue_distance=0
worker.attack_parameters={type='projectile',range=0,cooldown=60,ammo_category='melee',
  ammo_type={target_type='entity'},animation=worker.run_animation}
worker.ai_settings={destroy_when_commands_fail=false,allow_try_return_to_spawner=false,do_separation=false,join_attacks=false}
worker.steering={move={radius=0},stay={radius=0}}; worker.buildable_entities={}
for _,key in ipairs{'corpse','dying_explosion','dying_sound','walking_sound','working_sound','water_reflection',
    'warcry','factoriopedia_simulation','running_sound_animation_positions','damaged_trigger_effect'} do worker[key]=nil end
data:extend{worker}
data:extend{{type='technology',name='tc-programmable-drones',
  icon=art.technologies['tc-programmable-drones'].icon,icon_size=256,order='a-d-g',
  prerequisites={'tc-circuit-computers','robotics','fluid-handling'},effects=effects,
  unit={count=150,time=30,ingredients={{'automation-science-pack',1},{'logistic-science-pack',1},{'chemical-science-pack',1}}}}}
