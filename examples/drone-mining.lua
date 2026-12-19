return [[function start()
  local station = assert(peripheral.find('drone_station', 'red'), 'Connect a Drone Station')
  local fleet = station.getFleet()
  local id = assert(fleet.drones[1], 'Register a drone')
  computer.setState('home', fleet.station)
  computer.on('drone_complete', 'check')
  computer.every(60, 'check')
  computer.setState('job', station.submit(id, {op='deploy'}))
end

function check(event)
  local home = computer.getState('home')
  if event.peripheral and event.peripheral ~= home then return end
  local station = assert(peripheral.wrap(home, 'red'), 'Check the red wire')
  local job = computer.getState('job')
  local result = station.getResults(job)[1]
  if not result then return end
  assert(station.acknowledge(job))
  assert(result.status == 'completed', result.reason or result.status)
  local id = result.drone
  local stack = station.getDrone(id).cargo[1]
  local command
  if stack then
    assert(stack.name == 'iron-ore', 'Empty the drone first')
    command = {op='put', target=home, store='cargo', count=stack.count,
               item={name=stack.name, quality=stack.quality}}
  else
    local ore = station.scan(id, 8, {name='iron-ore'})[1]
    if not ore then
      print('No more iron ore in reach')
      computer.stop()
      return
    end
    command = {op='mine', target=ore.target, until_condition=1}
  end
  computer.setState('job', station.submit(id, command))
end
]]
