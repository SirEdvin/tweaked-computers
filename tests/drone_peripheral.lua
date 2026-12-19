local registry=require('scripts.registry')
local lifecycle=require('scripts.lifecycle')
local runtime=require('scripts.runtime.computer')
local shell=require('scripts.runtime.shell')
local M={}
local function connect(c,r,color)
  assert(lifecycle.connector(c,'network',color).connect_to(lifecycle.connector(r,'network',color)))
end
local function console(c,source,n)
  local ok,err=shell.evaluate(c,source,game.tick,n)
  assert(ok,serpent.line(err))
end
function M.setup(f,s)
  local r=f.home
  local body=assert(s.create_entity{name='tc-computer-shell',position={-4.5,-10.5},force='player',raise_built=true})
  local c=assert(registry.by_entity(body)); f.controller=c
  connect(c,r,'red')
  local program=[[
function start()
  local names=peripheral.getNames('red')
  assert(#names==1 and #peripheral.getNames('green')==0)
  local id=names[1]
  local station=peripheral.find('drone_station','red')
  assert(station and not peripheral.find('drone_station','green'))
  assert(peripheral.getType(id,'red')=='drone_station' and peripheral.wrap(id,'green')==nil)
  local meta=peripheral.describe(id,'red')
  assert(not meta.powered and meta.footprint.width==3 and meta.footprint.height==3)
  local fleet=peripheral.call(id,'red','getFleet')
  assert(#fleet.drones==5 and fleet.capacity==10 and fleet.energy==0 and fleet.reserved==0)
  local first=fleet.drones[1]; fleet.drones[1]='overwritten'
  assert(peripheral.wrap(id,'red').getFleet().drones[1]==first)
  assert(station.getFleet().station==fleet.station and station.getLimits().peripheral_call_bytes==65536)
  local ok,e=pcall(station.getFleet,nil); assert(not ok and e.code=='E_ARGUMENT')
  computer.setState('checked',id)
end]]
  assert(runtime.save(c.id,program,0)); assert(runtime.activate(c.id,game.tick))
end
function M.tick(f,tick)
  if tick~=f.start+15 then return end
  local c=f.controller
  assert(c.state.checked==f.home.id,serpent.line(c.diagnostic))
  c.shell={version=1,id='drone-test',pending={},pending_bytes=0}
  console(c,"station=peripheral.find('drone_station','red'); read=station.getFleet; assert(read().energy==0)",1)
  f.home.children.buffer.energy=12345
  console(c,"assert(peripheral.describe(peripheral.getName(station),'red').powered and read().energy==12345)",2)
end
function M.reload(f)
  local c=f.controller
  assert(c.state.checked==f.home.id)
  console(c,"assert(#read().drones==5 and read().energy==12345 and station.getFleet().station==read().station)",3)
end
function M.replaced(f,r)
  local c=f.controller
  connect(c,r,'red'); connect(c,r,'green')
  console(c,"local ok,e=pcall(read); assert(not ok and e.code=='E_UNREACHABLE'); assert(not peripheral.wrap('"..f.home.id.."','red'))",4)
  console(c,"local a=peripheral.find('drone_station','red'); local b=peripheral.find('drone_station','green'); assert(a.getFleet().station==b.getFleet().station and #a.getFleet().drones==0)",5)
  log('TC_DRONE_PERIPHERAL_OK')
end
return M
