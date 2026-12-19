-- Shared host-only physical tuning. Directions use Factorio 2.0's 16 positions.
local M = {}
M.drone_hardware={
  {name='tc-drone-station',kind='drone_station',roles={'network'},helpers={'buffer','tank'},
    ingredients={{'steel-chest',2},{'storage-tank',1},{'advanced-circuit',10},{'battery',10}}},
  {name='tc-drone-dock',kind='drone_dock',roles={},helpers={'tank'},
    ingredients={{'steel-chest',2},{'storage-tank',1},{'steel-plate',5}}},
  {name='tc-drone',ingredients={{'flying-robot-frame',1},{'advanced-circuit',4},{'steel-plate',2}}}
}
M.order={'computer','kv','monitor','logic','configurator','recipe_searcher','factoriopedia_interface','production_statistics','dashboard'}
M.devices={
  computer={name='tc-computer',width=1,roles={'network'},icon='arithmetic-combinator',
    ingredients={{'iron-plate',10},{'copper-plate',5},{'electronic-circuit',10},{'advanced-circuit',2}}},
  kv={name='tc-kv',width=1,roles={'network'},icon='steel-chest',
    ingredients={{'iron-plate',8},{'electronic-circuit',5},{'advanced-circuit',2}}},
  monitor={name='tc-monitor',width=1,roles={'network'},icon='display-panel',
    ingredients={{'iron-plate',4},{'copper-plate',2},{'electronic-circuit',5}}},
  logic={name='tc-logic',width=3,roles={'input','network','output'},icon='decider-combinator',
    ingredients={{'iron-plate',6},{'electronic-circuit',8}}},
  configurator={name='tc-configurator',width=2,roles={'network','targets'},icon='constant-combinator',
    ingredients={{'iron-plate',8},{'electronic-circuit',8},{'advanced-circuit',2}}},
  recipe_searcher={name='tc-recipe-searcher',width=1,roles={'network'},icon='lab',
    technology='tc-recipe-searcher',ingredients={{'steel-plate',10},{'advanced-circuit',5},{'processing-unit',2}}},
  factoriopedia_interface={name='tc-factoriopedia-interface',width=1,roles={'network'},icon='lab',
    technology='tc-recipe-searcher',ingredients={{'steel-plate',10},{'advanced-circuit',5},{'processing-unit',2}}},
  production_statistics={name='tc-production-statistics',width=1,roles={'network'},icon='lab',
    technology='tc-recipe-searcher',ingredients={{'iron-plate',8},{'electronic-circuit',5},{'advanced-circuit',2}}},
  dashboard={name='tc-dashboard',width=1,roles={'network'},icon='display-panel',
    ingredients={{'iron-plate',4},{'copper-plate',2},{'electronic-circuit',5}}}
}
M.by_name={}
M.pad_roles={}
for kind,def in pairs(M.devices) do
  def.technology=def.technology or 'tc-circuit-computers'
  def.entity_name=def.name..'-shell'
  M.by_name[def.name]=kind; M.by_name[def.entity_name]=kind
  for _,role in ipairs(def.roles) do
    if role~='network' then M.pad_roles[def.name..'-'..role..'-socket']=role end
  end
end
-- Warehouses are native containers, not one-row combinator shells.
M.drone_helpers={['tc-drone-tank']=true,['tc-drone-buffer']=true}
for _,def in ipairs(M.drone_hardware) do
  if def.kind then
    def.width=3; def.height=3; def.entity_name=def.name; def.technology='tc-programmable-drones'
    M.devices[def.kind]=def; M.by_name[def.name]=def.kind
  end
end
M.role_order={'input','network','output','targets'}
M.colors={input={1,0.6,0.2},network={0.25,0.8,1},output={0.55,1,0.25},targets={0.75,0.4,1}}
M.pad_box={{-0.22,-0.22},{0.22,0.22}}
function M.transform(x,y,direction)
  if direction==0 then return x,y end
  if direction==4 then return -y,x end
  if direction==8 then return -x,-y end
  if direction==12 then return y,-x end
  error('cardinal direction required',0)
end
function M.offset(kind,index,direction)
  local def=assert(M.devices[kind]); local x=index-(def.width+1)/2
  if def.helpers then return 0,0 end -- The container itself owns the connector.
  return M.transform(x,0,direction)
end
function M.pad_name(kind,role) return M.devices[kind].name..'-'..role..'-socket' end
function M.port_role(name) return M.pad_roles[name] end
-- Antenna ring centres of the CC-style models (art/model-points.json): north frame,
-- x east, y south, z up, in tiles. assets/generate.py rejects drift from the models.
M.antennas={computer={network={green={-0.445,-0.18,1.075},red={-0.445,-0.18,1.035}}},
  drone_station={network={green={-0.736,0.815,1.032},red={-1.01,0.815,1.032}}},
  configurator={network={green={-0.955,-0.18,1.015},red={-0.955,-0.18,0.975}},targets={green={0.945,-0.18,0.935},red={0.945,-0.18,0.895}}},
  dashboard={network={green={-0.445,-0.15,0.795},red={-0.445,-0.15,0.755}}},
  factoriopedia_interface={network={green={-0.435,-0.18,0.935},red={-0.435,-0.18,0.895}}},
  kv={network={green={-0.435,-0.18,1.015},red={-0.435,-0.18,0.975}}},
  logic={input={green={-1.445,-0.18,0.795},red={-1.445,-0.18,0.755}},network={green={0.0,-0.2,0.825},red={0.0,-0.2,0.785}},output={green={1.445,-0.18,0.795},red={1.445,-0.18,0.755}}},
  production_statistics={network={green={-0.435,-0.22,0.975},red={-0.435,-0.22,0.935}}},
  recipe_searcher={network={green={-0.435,-0.2,0.875},red={-0.435,-0.2,0.835}}}}
local function ring(kind,role,color,direction)
  local p=M.antennas[kind] and M.antennas[kind][role][color]
  if not p then return nil end
  local x,y=M.transform(p[1],p[2],direction)
  return x,y,p[3]
end
-- Contact centers in tile units, relative to the body: the drawn antenna ring
-- (ground point raised by its height), or the monitor's bezel studs.
function M.contact(kind,role,color,direction)
  local def=assert(M.devices[kind]); local index
  for i,r in ipairs(def.roles) do if r==role then index=i end end
  assert(index and (color=='red' or color=='green'),'invalid device contact')
  local x,y,z=ring(kind,role,color,direction)
  if x then return x,y-z/math.sqrt(2) end
  return M.transform(index-(def.width+1)/2+(color=='red' and -0.07 or 0.07),kind=='monitor' and -0.48 or -0.1,direction)
end
function M.points(kind,role,pad)
  local out={}
  for _,d in ipairs({0,4,8,12}) do
    local point={wire={},shadow={}}
    for _,c in ipairs({'red','green'}) do
      local x,y=M.contact(kind,role,c,d)
      -- The fixed sun casts a raised ring's shadow south-east of its ground point.
      local _,_,z=ring(kind,role,c,d)
      local sx,sy=x+0.15,y+0.1
      if z then sx,sy=x+z/math.sqrt(2),y+z/math.sqrt(2)+z/2 end
      if pad then
        local index; for i,r in ipairs(M.devices[kind].roles) do if r==role then index=i end end
        local px,py=M.offset(kind,index,d); x=x-px; y=y-py; sx=sx-px; sy=sy-py
      end
      point.wire[c]={x,y}; point.shadow[c]={sx,sy}
    end
    out[#out+1]=point
  end
  return out
end
function M.cardinal(direction) return direction==0 or direction==4 or direction==8 or direction==12 end
return M
