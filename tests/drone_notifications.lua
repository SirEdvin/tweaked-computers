local registry=require('scripts.registry')
local runtime=require('scripts.runtime.computer')
local lifecycle=require('scripts.lifecycle')
local shell=require('scripts.runtime.shell')
local limits=require('scripts.runtime.limits')
local peripheral=require('scripts.services.peripheral')
local authority=peripheral.authority
local M={}
local source=[[
function start()
  local obsolete=computer.on('drone_complete','notice')
  assert(computer.off(obsolete))
  computer.on('drone_complete','notice')
end
function notice(e)
  local fields={name=true,peripheral=true,wire=true,count=true,completed_tick=true,tick=true,sequence=true,computer_id=true,run_id=true}
  for k in pairs(e) do assert(fields[k]); fields[k]=nil end
  assert(e.sequence>0)
  assert(not next(fields) and e.computer_id==computer.getID() and type(e.run_id)=='string')
  assert(e.name=='drone_complete' and e.wire=='red' and e.count==2)
  assert(e.completed_tick<e.tick and not computer.getState('seen'))
  computer.setState('seen',e.peripheral)
  computer.setState('ended',e.completed_tick)
end
function filler(e) end
]]
local function run(c,src)
  local ok,err=shell.evaluate(c,src,game.tick,game.tick)
  assert(ok,src..': '..serpent.line(err))
end
function M.tick(f,tick)
  local t=tick-f.start
  local r=f.home
  local fleet=registry.get().fleet
  if t==17 then
    f.receivers={}
    for i=1,5 do
      local body=assert(r.body.surface.create_entity{name='tc-computer-shell',position={-3.5+i*2,-15.5},force='player',raise_built=true})
      local c=assert(registry.by_entity(body)); f.receivers[i]=c
      for _,wire in ipairs({'red','green'}) do
        assert(lifecycle.connector(c,'network',wire).connect_to(lifecycle.connector(r,'network',wire)))
      end
      local program=i==5 and source:gsub("e.wire=='red'","e.wire=='green'") or source
      assert(runtime.save(c.id,program,0)); assert(runtime.activate(c.id,tick))
    end
  elseif t==24 then
    assert(#fleet.listeners==5)
    run(f.controller,"local ok,e=pcall(computer.on,'drone_complete','notice'); assert(not ok and e.code=='E_UNSUPPORTED')")
    local writer=f.receivers[3]
    writer.shell={version=1,id='submit',pending={},pending_bytes=0}
    run(writer,"local s=peripheral.find('drone_station','green'); local ids=s.getFleet().drones; s.submit(ids[2],{op='recall'}); s.submit(ids[3],{op='recall'})")
    assert(runtime.stop(writer.id) and #fleet.listeners==4)
  elseif t==25 then
    assert(r.notice and r.notice.count==2 and r.notice.tick==tick and #r.results==2)
    assert(r.results[1].status=='failed' and r.results[2].status=='failed')
    run(f.controller,"local t=station.getResults(); assert(#t==2 and station.acknowledge(t[1].ticket) and station.acknowledge(t[2].ticket))")
    local full=f.receivers[2]
    for _=1,limits.event_queue_entries do assert(runtime.enqueue(full,'filler',{name='timer'},tick)) end
    assert(#r.results==0 and not full.loss)
    -- Change the paths after completion but before notice admission.
    for _,wire in ipairs({'red','green'}) do
      local station=lifecycle.connector(r,'network',wire)
      assert(lifecycle.connector(f.receivers[4],'network',wire).disconnect_from(station))
      assert(lifecycle.connector(f.receivers[5],'network',wire).disconnect_from(station))
    end
    assert(lifecycle.connector(f.receivers[5],'network','green').connect_to(lifecycle.connector(full,'network','green')))
    f.proofs=0
    peripheral.authority=function(c,id,...)
      if id==r.id then f.proofs=f.proofs+1 end
      return authority(c,id,...)
    end
  elseif t==31 then
    peripheral.authority=authority
    local c,full,writer,isolated,green=table.unpack(f.receivers)
    assert(c.status=='running' and c.state.seen==r.id and c.state.ended==f.start+25,serpent.line(c.diagnostic))
    assert(full.status=='running' and full.loss.totals.drone_complete.entries==1 and not full.state.seen)
    assert(not writer.state.seen and writer.status=='stopped' and not fleet.first and not r.notice)
    assert(isolated.status=='running' and not isolated.state.seen and green.state.seen==r.id,serpent.line(green.diagnostic))
    assert(f.proofs==3,'expected one proof per connected listener, got '..f.proofs)
    assert(runtime.stop(isolated.id) and runtime.stop(green.id))
    assert(runtime.stop(c.id) and runtime.stop(full.id) and #fleet.listeners==0)
    f.notified=true
    log('TC_DRONE_NOTICES_OK dual-wire=1 outcomes=2 lost=1 retired=5 proofs=3')
  end
end
return M
