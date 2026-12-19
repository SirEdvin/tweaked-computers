-- Host-only identities and entity ownership. LuaEntities never cross guest APIs.
local limits = require('scripts.runtime.limits')
local errors = require('scripts.runtime.errors')
local admission = require('scripts.runtime.admission')
local M = {recovery=settings.startup['tc-recovery-mode'].value}
local cleanup = {} -- Ephemeral host hooks, registered during control parsing.
local initializers = {}
function M.register_initializer(name,fn)
  assert(type(name)=='string' and type(fn)=='function' and not initializers[name])
  initializers[name]=fn
end
local function initialize_services(root)
  local names={}; for name in pairs(initializers) do names[#names+1]=name end; table.sort(names)
  for _,name in ipairs(names) do initializers[name](root) end
end
local store=require('scripts.scheduling-store')
M.scheduling_supported=store.scheduling_supported
M.retire_ready=store.retire_ready
M.ready_changed=store.ready_changed
M.ready_round=store.ready_round
M.next_timer=store.next_timer
M.timer_remove=store.timer_remove
M.timers_changed=store.timers_changed
M.maintenance_clock=store.maintenance_clock
M.maintenance_next=store.maintenance_next
M.clock_due=store.clock_due
M.maintenance_set=store.maintenance_set
M.maintenance_remove=store.maintenance_remove
M.register_initializer('00-service-deadlines',store.initialize)
M.register_initializer('drone-fleet',function(root)
  -- Older saves reach on_load before the configuration change. Only initialize here.
  if root.fleet==nil then root.fleet={version=1,drones={},units={}} end
end)
function M.viewer_changed(kind,index,session)
  local ok,problem=pcall(function()
    if M.maintenance_clock(kind).initialized~=1 then errors.raise('E_UNSUPPORTED','unsupported viewer deadlines; session retained') end
    if session then M.maintenance_set(kind,tostring(index),session,game.tick+(15-game.tick%15)%15)
    else M.maintenance_remove(kind,tostring(index)) end
  end)
  if not ok then M.get().scheduling_diagnostic=problem end
  return ok,problem
end
function M.art_changed(rec,tick)
  local root=M.get()
  if not rec or rec.native_carrier or not M.supported(root) or M.record(rec.id)~=rec then return end
  local valid,clock=pcall(M.maintenance_clock,'art')
  if not valid then root.scheduling_diagnostic=clock; return end
  if clock.initialized~=1 then return end
  M.maintenance_set('art',rec.id,rec,tick or game.tick)
end
function M.owned_outputs()
  local s=M.get().output_owners
  if type(s)~='table' or s.version~=1 or type(s.order)~='table' or type(s.records)~='table' or type(s.computers)~='table' then
    errors.raise('E_UNSUPPORTED','unsupported output ownership membership; data retained')
  end
  return s
end
function M.output_changed(rec)
  local s=M.owned_outputs(); local entry=s.records[rec.id]
  if entry and entry.computer_id then
    local owned=s.computers[entry.computer_id]
    if owned then owned[rec.id]=nil; if not next(owned) then s.computers[entry.computer_id]=nil end end
  end
  if not rec.output_owner then
    if entry then
      s.records[rec.id]=nil
      for i,item in ipairs(s.order) do if item==entry then table.remove(s.order,i); break end end
    end
    return
  end
  if not entry then
    entry={record=rec}; s.records[rec.id]=entry
    local i=#s.order+1
    while i>1 and s.order[i-1].record.id>rec.id do i=i-1 end
    table.insert(s.order,i,entry)
  end
  entry.computer_id=type(rec.output_owner)=='table' and rec.output_owner.computer_id or nil
  if type(entry.computer_id)=='string' then
    local owned=s.computers[entry.computer_id]
    if not owned then owned={}; s.computers[entry.computer_id]=owned end
    owned[rec.id]=entry
  else entry.computer_id=nil end
end
M.register_initializer('output-owners',function(root)
  if not M.supported(root) or root.output_owners~=nil then return end
  root.output_owners={version=1,order={},records={},computers={}}
  for _,id in ipairs(root.order) do
    local rec=root.devices[id]
    if rec and rec.kind=='logic' and rec.output_owner then M.output_changed(rec) end
  end
end)

local function track_destruction(root,rec)
  if rec.body.valid then
    local registration=script.register_on_object_destroyed(rec.body)
    rec.destruction_registration=registration
    if rec.kind=='radar' then root.radar_destructions[registration]=rec.id end
  end
end
function M.track_physical(rec)
  local root=M.get(); local body=rec.body
  if body.valid then
    local binding=root.entities[body.unit_number]
    if binding and binding.id==rec.id and binding.role=='body' then
      track_destruction(root,rec); binding.destruction_registration=rec.destruction_registration
    end
  end
  for role,entity in pairs(rec.children) do
    local binding=entity.valid and root.entities[entity.unit_number]
    if binding and binding.id==rec.id and binding.role==role then binding.destruction_registration=script.register_on_object_destroyed(entity) end
  end
end
local unsupported='Unsupported Tweaked Computers save format. Start a new save. To restore your backup, use the matching mod version.'
function M.initialize()
  assert(storage.tweaked_computers==nil,unsupported)
  local root={schema_version=limits.storage_version,next_id=1,next_sequence=1,
    entities={},computers={},devices={},player_drafts={},order={},ledger=admission.new(),
    scheduler={cursor=1,last_tick=-1,work_version=1,ready={},ready_count=0,ready_head=nil,deadlines={},deadline_positions={}},
    tracking_version=1,retained_count=0,radar_destructions={}}
  storage.tweaked_computers=root
  initialize_services(root)
  return root
end
function M.get() return storage.tweaked_computers end
function M.suspended()
  local r=M.get()
  return M.recovery or type(r)=='table' and r.recovery_failure~=nil
end
local monitor_observer
function M.register_monitor_observer(fn)
  assert(type(fn)=='function' and not monitor_observer)
  monitor_observer=fn
end
function M.monitor_changed(rec,topology)
  M.art_changed(rec)
  if monitor_observer then monitor_observer(M.get(),rec,topology) end
end
function M.supported(root)
  return type(root)=='table' and root.schema_version==limits.storage_version and root.tracking_version==1
    and errors.integer(root.retained_count,0,9007199254740991) and type(root.radar_destructions)=='table'
end
-- Read-only on load, including a peer joining between ticks.
function M.retained()
  local root=M.get()
  assert(type(root)=='table' and not getmetatable(root) and M.supported(root) and M.scheduling_supported(root)
    and errors.integer(root.next_id,1,9007199254740991) and errors.integer(root.next_sequence,1,9007199254740991)
    and type(root.entities)=='table' and type(root.computers)=='table' and type(root.devices)=='table'
    and type(root.order)=='table' and type(root.player_drafts)=='table'
    and (root.fleet==nil or type(root.fleet)=='table' and not getmetatable(root.fleet)
      and root.fleet.version==1 and type(root.fleet.drones)=='table' and type(root.fleet.units)=='table'
      and root.fleet.drones~=root.fleet.units)
    and (root.topology_interests==nil or type(root.topology_interests)=='table' and root.topology_interests.version==2)
    and (root.monitors==nil or type(root.monitors)=='table' and root.monitors.notification_version==1)
    and store.clocks_supported(root.scheduler.due_work,root.fleet==nil)
    and errors.integer(root.scheduler.last_tick,-1,9007199254740991)
    and admission.valid(root.ledger) and (root.ledger.maintenance==nil or root.ledger.maintenance==root.scheduler),unsupported)
  local count,ordered=0,{}
  for index,id in pairs(root.order) do
    local rec=M.record(id)
    assert(errors.integer(index,1,#root.order) and type(rec)=='table' and rec.kind~='radar' and not ordered[id],unsupported)
    ordered[id]=true
  end
  for _,records in ipairs({root.computers,root.devices}) do
    for id,rec in pairs(records) do
      assert(type(id)=='string' and type(rec)=='table' and rec.id==id and rec.schema_version==1
        and type(rec.kind)=='string' and (rec.kind=='computer')==(records==root.computers)
        and (root.fleet~=nil or rec.kind~='drone_station' and rec.kind~='drone_dock')
        and (ordered[id] or rec.kind=='radar') and type(rec.bound_units)=='table' and type(rec.children)=='table',unsupported)
      for unit in pairs(rec.bound_units) do
        local binding=root.entities[unit]
        assert(type(binding)=='table' and binding.id==id,unsupported)
      end
      count=count+1
    end
  end
  assert(count==root.retained_count,unsupported)
  for unit,binding in pairs(root.entities) do
    local rec=type(binding)=='table' and M.record(binding.id)
    assert(rec and rec.bound_units[unit],unsupported)
  end
  return root
end
function M.reconfigure(event)
  local change=event and event.mod_changes[script.mod_name]
  assert(not change or change.old_version,unsupported)
  local root=M.retained()
  assert(root.ledger.tick<=game.tick,unsupported)
  initialize_services(root)
  return root
end
local function writable()
  local root=M.get()
  if not M.supported(root) then errors.raise('E_UNSUPPORTED','unsupported storage schema; source/data retained') end
  return root
end
function M.sequence()
  local root=writable(); local n=root.next_sequence
  if not errors.integer(n,1,9007199254740990) then errors.raise('E_CAPACITY','identity sequence exhausted') end
  root.next_sequence=n+1; return n
end
function M.record(id)
  local root=M.get()
  if not root then return nil end
  return root.computers and root.computers[id] or root.devices and root.devices[id]
end
function M.computer(id)
  local record=M.record(id)
  if not record or record.kind~='computer' then errors.raise('E_NOT_FOUND','computer identity not found') end
  return record
end
function M.by_entity(entity)
  local root=M.get()
  if not root or not entity or not entity.valid then return nil end
  local binding=root.entities[entity.unit_number]
  if not binding then return nil end
  local rec=M.record(binding.id)
  if not rec then return nil end
  local bound=binding.role=='body' and rec.body or rec.children[binding.role]
  if bound~=entity then return nil end -- Native number reuse must never retarget an ID.
  return rec,binding.role
end
function M.register(kind,body)
  local root=writable()
  if type(kind)~='string' or #kind==0 or #kind>limits.identifier_bytes then errors.raise('E_ARGUMENT','invalid device kind') end
  if kind~='radar' then M.maintenance_clock('physical') end
  if not body or not body.valid or not body.unit_number then errors.raise('E_ARGUMENT','valid numbered entity required') end
  if root.entities[body.unit_number] then errors.raise('E_ARGUMENT','entity already bound') end
  if root.retained_count>=limits.registry_entries then errors.raise('E_CAPACITY','placed identity capacity reached') end
  if not errors.integer(root.next_id,1,9007199254740990) then errors.raise('E_CAPACITY','identity capacity exhausted') end
  local id='tc-'..string.format('%.0f',root.next_id); root.next_id=root.next_id+1
  local rec={schema_version=1,id=id,generation=1,kind=kind,body=body,children={},bound_units={[body.unit_number]=true},
    force_index=body.force.index,surface_index=body.surface.index,powered=true}
  track_destruction(root,rec)
  if kind=='computer' then
    rec.saved_source=''; rec.saved_revision=0; rec.run_generation=0; rec.status='stopped'
    rec.state={}; rec.state_bytes=16; rec.state_sizes={}
    rec.logs={}; rec.log_bytes=0; rec.queue={}; rec.queue_bytes=0
    rec.timers={}; rec.subscriptions={}
    root.computers[id]=rec
  else root.devices[id]=rec end
  root.entities[body.unit_number]={id=id,role='body',generation=rec.generation,destruction_registration=rec.destruction_registration}
  root.retained_count=root.retained_count+1
  if kind~='radar' then
    root.order[#root.order+1]=id
    M.maintenance_set('physical',id,rec,game.tick+1+body.unit_number%limits.topology_latency_ticks)
  end
  if kind=='monitor' then M.monitor_changed(rec,true) end
  return rec
end
function M.bind_child(id,role,entity)
  local root=writable(); local rec=M.record(id)
  if not rec then errors.raise('E_NOT_FOUND','owner not found') end
  if type(role)~='string' or #role==0 or #role>limits.identifier_bytes or role=='body' then errors.raise('E_ARGUMENT','invalid child role') end
  if not entity or not entity.valid or not entity.unit_number then errors.raise('E_ARGUMENT','valid numbered child required') end
  if rec.children[role] or root.entities[entity.unit_number] then errors.raise('E_ARGUMENT','role/entity already owned') end
  local count=0; for _ in pairs(rec.children) do count=count+1 end
  if count>=limits.owned_children then errors.raise('E_CAPACITY','owned component capacity reached') end
  if entity.force.index~=rec.force_index or entity.surface.index~=rec.surface_index then errors.raise('E_ARGUMENT','child force/surface mismatch') end
  rec.children[role]=entity; root.entities[entity.unit_number]={id=id,role=role,generation=rec.generation,
    destruction_registration=script.register_on_object_destroyed(entity)}
  rec.bound_units[entity.unit_number]=true
end
local function unbind(root,rec,role)
  for unit in pairs(rec.bound_units) do
    local binding=root.entities[unit]
    if binding and binding.id==rec.id and (not role or binding.role==role) then
      root.entities[unit]=nil
      rec.bound_units[unit]=nil
    end
  end
end
function M.unbind_child(id,role)
  local root=writable(); local rec=M.record(id)
  if not rec or not rec.children[role] then return nil end
  local entity=rec.children[role]; rec.children[role]=nil
  unbind(root,rec,role)
  return entity
end
-- Publish a fully staged physical replacement without replacing logical data,
-- generations, aliases, queues or active runs. All native work precedes this call.
function M.replace_physical(rec,body,children)
  local root=writable()
  M.maintenance_clock('physical')
  assert(M.record(rec.id)==rec and body.valid and not root.entities[body.unit_number])
  for _,child in pairs(children) do assert(child.valid and not root.entities[child.unit_number]) end
  unbind(root,rec)
  rec.body=body; rec.children=children; rec.layout_version=2
  if rec.kind=='monitor' then M.monitor_changed(rec,true) end
  root.entities[body.unit_number]={id=rec.id,role='body',generation=rec.generation}
  rec.bound_units[body.unit_number]=true
  for role,child in pairs(children) do
    root.entities[child.unit_number]={id=rec.id,role=role,generation=rec.generation}
    rec.bound_units[child.unit_number]=true
  end
  M.track_physical(rec)
  M.maintenance_set('physical',rec.id,rec,game.tick+1)
end
function M.register_cleanup(name,fn)
  assert(type(name)=='string' and type(fn)=='function' and not cleanup[name],'invalid/duplicate host cleanup')
  local n=0; for _ in pairs(cleanup) do n=n+1 end; assert(n<limits.host_hooks,'host cleanup capacity')
  cleanup[name]=fn
end
function M.cleanup(rec,run_id,reason,removing)
  -- Hooks cannot depend on compiling user code. Invoke every registered hook even
  -- when one adapter fails, and retain its recovery diagnostic for the host.
  local names={}; for name in pairs(cleanup) do names[#names+1]=name end; table.sort(names)
  local failures={}
  for _,name in ipairs(names) do
    local ok,e=pcall(cleanup[name],rec,run_id,reason,removing)
    if not ok then failures[#failures+1]={adapter=name,message=type(e)=='string' and e:sub(1,256) or 'host cleanup failed'} end
  end
  if #failures>0 then rec.cleanup_failures=failures else rec.cleanup_failures=nil end
  return #failures==0
end
function M.remove(id,reason)
  local root=writable(); local rec=M.record(id)
  if not rec then return false end
  if rec.kind~='radar' then
    local valid,problem=pcall(M.maintenance_clock,'physical')
    if not valid then root.scheduling_diagnostic=problem; return false end
  end
  if rec.kind=='kv' or rec.loss then
    local valid,problem=pcall(M.maintenance_clock,rec.kind=='kv' and 'kv' or 'loss')
    if not valid then root.scheduling_diagnostic=problem; return false end
  end
  if not rec.native_carrier then
    local valid,problem=pcall(M.maintenance_clock,'art')
    if not valid then root.scheduling_diagnostic=problem; return false end
  end
  if not M.cleanup(rec,rec.run_id,reason or 'removed',true) then
    rec.status='faulted'; rec.diagnostic=errors.new('E_ENGINE','cleanup failed; entity/data retained for recovery')
    M.art_changed(rec)
    return false
  end
  if rec.kind=='monitor' then M.monitor_changed(rec,true) end
  rec.status='removed'; rec.queue={}; rec.timers={}; rec.subscriptions={}
  M.ready_changed(rec); M.timer_remove(rec.id)
  if rec.kind~='radar' then M.maintenance_remove('physical',rec.id) end
  if rec.kind=='kv' then M.maintenance_remove('kv',rec.id) end
  if rec.loss then M.maintenance_remove('loss',rec.id) end
  if not rec.native_carrier then M.maintenance_remove('art',rec.id) end
  unbind(root,rec)
  root.computers[id]=nil; root.devices[id]=nil
  root.retained_count=root.retained_count-1
  if rec.destruction_registration then root.radar_destructions[rec.destruction_registration]=nil end
  for i,x in ipairs(root.order) do
    if x==id then
      table.remove(root.order,i)
      if i<root.scheduler.cursor then root.scheduler.cursor=root.scheduler.cursor-1 end
      break
    end
  end
  -- Ledger identities remain until real clock advancement: removal never renews credits.
  return true
end
M.register_initializer('ui-refresh-deadlines',function(root)
  if not M.supported(root) or not M.scheduling_supported(root) then return end
  for _,kind in ipairs({'editor','inspector'}) do
    local valid,clock=pcall(M.maintenance_clock,kind)
    if not valid then root.scheduling_diagnostic=clock; return end
    if clock.initialized==nil then
      clock.initialized=1
      local all=kind=='editor' and root.player_drafts or root.peripheral_inspectors or {}
      for index,value in pairs(all) do
        local session=value; if kind=='editor' then session=value.session end
        if session then M.viewer_changed(kind,index,session) end
      end
    end
  end
end)
return M
