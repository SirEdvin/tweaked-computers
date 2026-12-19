return [[function start()
  local station = assert(peripheral.find('drone_station', 'red'), 'Connect a Drone Station')
  local fleet = station.getFleet()
  local id = assert(fleet.drones[1], 'Register a drone')
  local p = station.getDrone(id).position
  local item = {name='assembling-machine-1'}
  computer.setState('home', fleet.station)
  computer.setState('job', station.submit(id, {
    {op='take', target=fleet.station, store='cargo', item=item, count=1},
    {op='deploy'},
    {op='place', item=item, position={x=p.x+5, y=p.y}, direction='north'}
  }))
  computer.every(30, 'check')
end

function check(event)
  local station = assert(peripheral.wrap(computer.getState('home'), 'red'), 'Check the red wire')
  local job = computer.getState('job')
  local result = station.getResults(job)[1]
  if not result then return end
  assert(station.acknowledge(job))
  assert(result.status == 'completed', result.reason or result.status)
  if result.placed then
    local configure = {op='setRecipe', target=result.placed, recipe='iron-gear-wheel'}
    computer.setState('job', station.submit(result.drone, {configure, {op='recall'}}))
  else
    print('Assembler ready for iron plates')
    computer.cancelTimer(event.timer_id)
  end
end
]]
