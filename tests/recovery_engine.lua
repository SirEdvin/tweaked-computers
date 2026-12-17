-- Production scheduler and physical computers. The editor player is a GUI double.
local registry=require('scripts.registry')
local runtime=require('scripts.runtime.computer')
local shell=require('scripts.runtime.shell')
local scheduler=require('scripts.scheduler')
local lifecycle=require('scripts.lifecycle')
local defs=require('scripts.device-definitions')
local editor=require('scripts.ui.editor')
local model=require('scripts.ui.editor-model')
local players=require('tests.editor_contract')
local repairs=require('tests.editor_cold')
local M={}
local compiler=require('scripts.runtime.compiler')
local principal=require('scripts.runtime.principal')
local logic=require('scripts.services.logic')
local kv=require('scripts.services.kv')
local monitor=require('scripts.services.monitor')
local display=require('scripts.monitor-model')
local dashboard=require('scripts.services.dashboard')
local view=require('scripts.ui.dashboard')
local function nop() end
local function connector(r,color) return assert(lifecycle.connector(r,'network',color)) end
local clear=lifecycle.clear_output
local function fail_clear(r)
  if r.id==storage.recovery_test.failed then error('fixture: output unavailable') end
  clear(r)
end
local source=[[
function prepare()
  computer.setState('preserved',17)
  computer.log('retained')
  for _,wire in ipairs({'red','green'}) do
    local io=peripheral.find('logic_handler',wire)
    io.setOutput({{signal={type='virtual',name='signal-A'},count=17}})
    io.subscribe({input='red'},'sample')
  end
  local panel=peripheral.find('dashboard','green')
  panel.setTab(1,{title='Repair',content={type='button',id='check',text='Check'}})
  panel.subscribe('clicked')
  computer.after(1,'elapsed')
  computer.every(17,'periodic')
  computer.on('peripheral_attach','record')
end
function clicked() computer.setState('click',true) end
function periodic(e)
  computer.setState('first',e.scheduled_tick)
  assert(e.missed==math.floor((e.tick-e.scheduled_tick)/e.interval_ticks))
  computer.setState('missed',e.missed)
  computer.setState('periods',(computer.getState('periods') or 0)+1)
  computer.cancelTimer(e.timer_id)
end
function sample(e) assert(e.resync and #e.previous==0 and e.current[1].count==23); computer.setState('samples',(computer.getState('samples') or 0)+1) end
function start() computer.setState('boots',(computer.getState('boots') or 0)+1) end
function record(e) computer.setState('order',(computer.getState('order') or '')..e.tag) end
function elapsed(e) computer.setState('elapsed',(computer.getState('elapsed') or 0)+1) end
]]
local function build(kind,x,y)
  local body=assert(game.surfaces[1].create_entity{name=defs.devices[kind].entity_name,position={x,y},force='player'})
  return assert(lifecycle.build(body))
end
local with_player,queue=players.with_player,players.queue
local function arm_click(panel)
  local player=players.player(4100,panel.body)
  with_player(player,function()
    assert(view.open(player,panel.id)); view.tick(game.tick,nop)
    local s=registry.get().dashboard_sessions[player.index]
    assert(dashboard.click(panel,1,'check',player.index,s.token,game.tick))
    view.close(player)
  end)
end
function M.run()
  assert(not registry.recovery)
  local c=build('computer',0,0)
  local red,green=build('logic',4,0),build('logic',0,4)
  assert(connector(c,'red').connect_to(connector(red,'red')))
  assert(connector(c,'green').connect_to(connector(green,'green')))
  local panel=build('dashboard',4,4)
  assert(connector(green,'green').connect_to(connector(panel,'green')))
  local input=assert(game.surfaces[1].create_entity{name='constant-combinator',position={-3,4},force='player'})
  assert(input.get_wire_connector(defines.wire_connector_id.circuit_red,true).connect_to(lifecycle.connector(green,'input','red')))
  local db=build('kv',-4,0)
  kv.methods.set(nil,db,'red',game.tick,nop,'permanent','kept')
  kv.methods.set(nil,db,'red',game.tick,nop,'temporary','expires')
  kv.methods.expire(nil,db,'red',game.tick,nop,'temporary',1)
  local tile=build('monitor',0,-4); monitor.reconcile(game.tick,nop)
  local screen=assert(monitor.resolve(tile)).model
  display.calls.write(screen,nop,'K')
  runtime.save(c.id,source,0); assert(runtime.activate(c.id,game.tick))
  local ok,why=compiler.run(c.active,'prepare',{},function(g) return runtime.services(c,game.tick,g) end,runtime.context(c,game.tick))
  assert(ok,why and why.message)
  local timer,period
  for id,t in pairs(c.timers) do if t.interval then period=id else timer=id end end
  assert(runtime.emit(c.id,'peripheral_attach',{tag='a'},game.tick))
  assert(runtime.emit(c.id,'peripheral_attach',{tag='b'},game.tick))
  arm_click(panel)
  queue(c,"computer.setState('command',true)")
  queue(c,"computer.setState('authorized',retained)")
  local ok,problem=shell.evaluate(c,[[retained=42; peripheral.find('logic_handler','green').setOutput({{signal={type='virtual',name='signal-B'},count=19}})]],game.tick,1)
  assert(ok,problem and problem.message)
  assert(red.output_owner.kind=='program' and green.output_owner.kind=='shell')
  assert(principal.cleanup(c,{kind='shell',id='retired'},'reset'))
  assert(logic.inspect_output(green,nop)[1].count==19)
  local removed=build('computer',-4,-4)
  runtime.save(removed.id,source,0); assert(runtime.activate(removed.id,game.tick))
  local live,stale
  for id,sub in pairs(c.subscriptions) do
    if sub.event_name=='signal_changed' then
      if sub.details.wire=='green' then live=id else stale=id end
    end
  end
  storage.recovery_test={id=c.id,run=c.run_id,queue=c.queue,first=c.queue[1],pending=c.shell.pending[1],
    active=c.active,saved=c.saved_revision,session=c.shell.id,authorized=c.shell.pending[2],input=input,
    period=period,aligned=c.timers[period].deadline,panel=panel.id,click=c.queue[4],
    failed=red.id,green=green.id,removed=removed.id,db=db.id,tile=tile.id,screen=screen,
    live=assert(live),stale=assert(stale),values=assert(c.shell.values),log=c.logs[1],
    timer=timer,deadline=c.timers[timer].deadline,head=registry.get().scheduler.ready_head,passes=0}
  storage.recovery_test.repairs=repairs.arm_recovery(build,queue)
  log('TC_RECOVERY_ARMED')
end
local function unchanged(x,c)
  assert(c.run_id==x.run and c.status=='running' and not c.last_dispatch_tick and c.state.preserved==17 and not c.state.boots and not c.state.command)
  assert(c.active==x.active and c.active.source==source and c.saved_source==source and c.saved_revision==x.saved)
  assert(c.shell.id==x.session and c.shell.pending[2]==x.authorized and not c.state.authorized)
  assert(c.timers[x.period].deadline==x.aligned and not c.state.periods)
  assert(c.queue[4]==x.click and x.click.event.name=='dashboard_click' and not c.state.click)
  assert(c.queue==x.queue and #c.queue==4 and c.queue[1]==x.first and c.queue[1].event.name=='start')
  assert(c.queue[2].event.tag=='a' and c.queue[3].event.tag=='b' and next(c.subscriptions))
  assert(c.timers[x.timer].deadline==x.deadline and registry.get().scheduler.ready_head==x.head)
  assert(shell.waiting(c) and c.shell.pending[1]==x.pending and c.shell.values==x.values)
  assert(c.subscriptions[x.live] and #c.logs==1 and c.logs[1]==x.log and x.log.text=='retained')
end
local started,frozen,live_player
function M.on_load()
  local x=storage.recovery_test
  unchanged(x,registry.computer(x.id))
  if x.passes>0 then repairs.check_repair(x.repairs,false) end
  lifecycle.clear_output=fail_clear
end
function M.on_configuration_changed()
  local x=storage.recovery_test
  unchanged(x,registry.computer(x.id))
  assert(registry.recovery==(x.passes==0))
end
function M.on_tick(event)
  if frozen then return end
  local x=storage.recovery_test; local c=registry.computer(x.id)
  local tick=event.tick; started=started or tick
  assert(tick-started<120)
  local red,green=registry.record(x.failed),registry.record(x.green)
  if not registry.recovery and tick-started==2 then lifecycle.clear_output=clear end
  if not live_player then
    assert(model.session(x.authorized.player).token==x.authorized.token)
    live_player=queue(c,nil,x.authorized)
  end
  with_player(live_player,function() scheduler.tick(tick) end)
  if not registry.suspended() and not x.resumed then
    x.resumed=tick
    local next_due=c.timers[x.period].deadline
    assert(next_due>tick and next_due<=tick+17 and (next_due-x.aligned)%17==0)
    assert(c.shell.status:find('Canceled',1,true) and c.shell.pending[1]==x.authorized)
  end
  assert(not green.output_owner and #logic.inspect_output(green,nop)==0)
  local entries=registry.record(x.db).database.entries
  assert(entries.permanent.value=='kept')
  assert(monitor.resolve(registry.record(x.tile)).model==x.screen and display.cell(x.screen,1,1)[1]==string.byte('K'))
  if registry.recovery or tick-started<2 then
    assert(registry.get().recovery_failure[1]==c.id and registry.suspended())
    assert(red.output_owner and logic.inspect_output(red,nop)[1].count==17)
    unchanged(x,c)
    if not registry.recovery then assert(not scheduler.dispatch(c,tick)); return end
  else
    assert(not registry.suspended() and not red.output_owner and #logic.inspect_output(red,nop)==0)
  end
  if registry.recovery then
    assert(x.passes<2)
    assert(not dashboard.click(registry.record(x.panel),1,'check',4100,x.click.dashboard.token,tick))
    if x.passes==0 and tick-started<3 then
      local cb=x.input.get_or_create_control_behavior()
      for i=cb.sections_count,1,-1 do cb.remove_section(i) end
      cb.add_section().filters={{index=1,value={type='virtual',name='signal-A',quality='normal'},min=21+tick-started}}
      cb.enabled=true
    end
    assert(not scheduler.dispatch(c,tick) and not shell.dispatch(c,tick))
    scheduler.advance_timers(c,tick,function() error('timer admission during recovery') end)
    assert(not shell.evaluate(c,x.pending.source,tick,x.pending.id))
    local ok,problem=pcall(shell.submit,c,x.authorized.source,x.authorized.player,x.authorized.token,tick,c.shell.id)
    assert(not ok and problem.code=='E_UNSUPPORTED')
    assert(not runtime.emit(c.id,'peripheral_attach',{tag='unexpected'},tick))
    assert(not runtime.enqueue(c,'record',{name='monitor_touch'},tick))
    assert(not runtime.enqueue(c,'start',{name='timer'},tick))
    unchanged(x,c)
    if x.passes==0 and tick==started then
      repairs.repair(x.repairs,tick)
      assert(lifecycle.remove(x.removed,'removed',true))
      assert(connector(c,'red').disconnect_from(connector(red,'red')))
    end
    if tick-started<(x.passes==0 and 64 or 8) then return end
    assert(not c.subscriptions[x.stale] and not entries.temporary and not registry.record(x.removed))
    repairs.check_repair(x.repairs,false)
    assert(tick>x.deadline)
    x.passes=x.passes+1; frozen=true
    game.server_save(x.passes==1 and 'suspend' or 'suspend-again')
    log(x.passes==1 and 'TC_SUSPENDED_OK' or 'TC_RESAVED_OK')
  else
    assert(x.passes==2 and c.run_id==x.run and not c.state.command)
    if tick-started<18 then return end
    assert(c.state.boots==1 and c.state.elapsed==1 and c.state.order=='ab')
    assert(not registry.record(x.removed) and c.state.samples==1 and not c.subscriptions[x.stale])
    assert(c.state.first==x.aligned and c.state.periods==1 and c.state.missed>=1)
    assert(not c.state.click and c.state.authorized==42 and c.shell.status:find('Completed',1,true))
    assert(not next(c.timers) and #c.queue==0 and not shell.waiting(c))
    repairs.check_repair(x.repairs,true)
    frozen=true; log('TC_COLD_OK recovery FIFO stale-command-canceled live-command-completed coalesced resynced no-replay')
  end
end
return M
