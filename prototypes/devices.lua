local defs=require('scripts.device-definitions')
local empty={filename='__core__/graphics/empty.png',width=1,height=1}
local art=require('assets.sprites')
for _,kind in ipairs(defs.order) do
  local def=defs.devices[kind]
  local icon=art.devices[kind].icon
  local pictures={}
  for _,direction in ipairs({'north','east','south','west'}) do
    local image=art.devices[kind][direction]
    pictures[direction]={layers={table.deepcopy(image.shadow),table.deepcopy(image.body)}}
    -- Status sprites are separate so stopped, powered, faulted and running
    -- devices update without replacing the native body or its wire endpoints.
    for _,state in ipairs({'off','unpowered','powered','fault','blinking'}) do
      local source=image.states[state]
      for frame=0,(source.frame_count or 1)-1 do
        local sprite=table.deepcopy(source)
        sprite.type='sprite'; sprite.name='tc-status-'..kind..'-'..direction..'-'..state..'-'..frame
        sprite.x=frame*sprite.width
        sprite.frame_count=nil; sprite.line_length=nil; sprite.animation_speed=nil
        data:extend{sprite}
      end
      -- The engine animates a running light; frame sprites stay for retained render objects.
      if source.frame_count then
        local animation=table.deepcopy(source)
        animation.type='animation'; animation.name='tc-status-'..kind..'-'..direction..'-'..state
        data:extend{animation}
      end
    end
  end
  local shell=table.deepcopy(data.raw['constant-combinator']['constant-combinator'])
  shell.name=def.entity_name; shell.icon=icon; shell.icon_size=64
  shell.localised_name={'entity-name.'..def.name}
  shell.localised_description={'entity-description.'..def.name}
  shell.flags={'placeable-neutral','player-creation'}
  shell.minable={mining_time=0.3,result=def.name}; shell.max_health=200
  shell.fast_replaceable_group=nil; shell.next_upgrade=nil; shell.allow_copy_paste=true
  shell.tile_width=def.width; shell.tile_height=1; shell.selection_priority=40
  shell.collision_box={{-def.width/2+0.1,-0.4},{def.width/2-0.1,0.4}}
  shell.selection_box={{-def.width/2,-0.5},{def.width/2,0.5}}
  shell.sprites=pictures; shell.activity_led_sprites=nil; shell.activity_led_light=nil
  shell.activity_led_light_offsets={{0,0},{0,0},{0,0},{0,0}}
  shell.circuit_wire_connection_points=defs.points(kind,'network',false)
  shell.circuit_wire_max_distance=9
  data:extend{shell,
    {type=(kind=='computer' or kind=='kv' or kind=='monitor' or kind=='dashboard') and 'item-with-tags' or 'item',name=def.name,
      icon=icon,icon_size=64,subgroup='circuit-network',order='z[tc]-'..kind,
      place_result=def.entity_name,stack_size=(kind=='computer' or kind=='kv' or kind=='dashboard') and 1 or 50},
    {type='recipe',name=def.name,enabled=false,energy_required=2,
      ingredients=(function() local out={}; for _,v in ipairs(def.ingredients) do out[#out+1]={type='item',name=v[1],amount=v[2]} end; return out end)(),
      results={{type='item',name=def.name,amount=1}},auto_recycle=false}}
  for _,role in ipairs(def.roles) do if role~='network' then
    local pad=table.deepcopy(data.raw['constant-combinator']['constant-combinator'])
    pad.name=defs.pad_name(kind,role); pad.localised_name={'entity-name.'..pad.name}
    pad.localised_description={'entity-description.tc-port-'..role}
    pad.flags={'placeable-off-grid','player-creation','not-deconstructable','not-upgradable','hide-alt-info'}
    pad.hidden=true; pad.hidden_in_factoriopedia=true; pad.allow_copy_paste=false
    pad.minable=nil; pad.corpse=nil; pad.dying_explosion=nil
    pad.fast_replaceable_group=nil; pad.next_upgrade=nil; pad.collision_mask={layers={}}
    pad.collision_box={{0,0},{0,0}}; pad.selection_box=table.deepcopy(defs.pad_box)
    pad.selection_priority=60; pad.tile_width=1; pad.tile_height=1
    pad.sprites={north=empty,east=empty,south=empty,west=empty}
    pad.activity_led_sprites=nil; pad.activity_led_light=nil
    pad.activity_led_light_offsets={{0,0},{0,0},{0,0},{0,0}}
    pad.circuit_wire_connection_points=defs.points(kind,role,true); pad.circuit_wire_max_distance=9
    pad.placeable_by={item=pad.name,count=1}
    data:extend{pad,{type='item',name=pad.name,icon='__core__/graphics/empty.png',icon_size=1,
      hidden=true,hidden_in_factoriopedia=true,place_result=pad.name,stack_size=1,auto_recycle=false}}
  end end
end
local effects={}
for _,kind in ipairs(defs.order) do
  local def=defs.devices[kind]
  effects[def.technology]=effects[def.technology] or {}
  local owned=effects[def.technology]; owned[#owned+1]={type='unlock-recipe',recipe=def.name}
end
data:extend{{type='technology',name='tc-circuit-computers',icon=art.technologies['tc-circuit-computers'].icon,icon_size=256,
  prerequisites={'circuit-network','advanced-circuit'},effects=effects['tc-circuit-computers'],
  unit={count=100,ingredients={{'automation-science-pack',1},{'logistic-science-pack',1}},time=30},order='a-d-e'},
  {type='technology',name='tc-recipe-searcher',icon=art.technologies['tc-recipe-searcher'].icon,icon_size=256,
    prerequisites={'tc-circuit-computers','utility-science-pack'},effects=effects['tc-recipe-searcher'],
    unit={count=200,ingredients={{'automation-science-pack',1},{'logistic-science-pack',1},{'utility-science-pack',1}},time=60},order='a-d-f'}}
