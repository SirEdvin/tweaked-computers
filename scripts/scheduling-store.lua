-- Save-backed ready rotation, deadline heaps and ordered interest lists.
local limits = require('scripts.runtime.limits')
local errors = require('scripts.runtime.errors')
local M={}
function M.scheduling_supported(root)
  local s=root and root.scheduler
  return type(s)=='table' and s.work_version==1 and type(s.ready)=='table'
    and type(s.deadlines)=='table' and type(s.deadline_positions)=='table'
    and errors.integer(s.ready_count,0,limits.registry_entries)
    and (s.ready_head==nil and s.ready_count==0 or type(s.ready_head)=='string' and s.ready_count>0)
end
local function work_state()
  local root=storage.tweaked_computers
  local s=root and root.scheduler
  if not M.scheduling_supported(root) then errors.raise('E_UNSUPPORTED','unsupported scheduling membership; source/data retained') end
  return s
end
local function ready_remove(s,id)
  local item=s.ready[id]
  if not item then return end
  if item.next==id then s.ready_head=nil
  else
    s.ready[item.previous].next=item.next
    s.ready[item.next].previous=item.previous
    if s.ready_head==id then s.ready_head=item.next end
  end
  s.ready[id]=nil
  s.ready_count=s.ready_count-1
end
function M.retire_ready(item)
  local s=work_state()
  if s.ready[item.id]==item then ready_remove(s,item.id) end
end
function M.ready_changed(rec)
  local s=work_state()
  local shell=rec.shell
  local pending=shell and shell.version==1 and type(shell.pending)=='table' and #shell.pending>0
  local wanted=rec.kind=='computer' and rec.status~='removed'
    and (rec.status=='running' and #rec.queue>0 or pending)
  local old=s.ready[rec.id]
  if old and (old.generation~=rec.generation or old.run_id~=rec.run_id
    or old.shell_id~=(shell and shell.id)) then ready_remove(s,rec.id); old=nil end
  if not wanted then ready_remove(s,rec.id); return end
  if old then return end
  local id=rec.id
  local item={id=id,generation=rec.generation,run_id=rec.run_id,shell_id=shell and shell.id}
  if s.ready_head then
    local head=s.ready[s.ready_head]; local tail=s.ready[head.previous]
    item.previous=tail.id; item.next=head.id; tail.next=id; head.previous=id
  else s.ready_head=id; item.previous=id; item.next=id end
  s.ready[id]=item
  s.ready_count=s.ready_count+1
end
function M.ready_round(admit)
  local s=work_state(); local head=s.ready_head; local result={}
  if not head then return result end
  local id=head
  repeat
    if not admit(1) then result.partial=true; return result end
    local item=s.ready[id]
    if #result>=s.ready_count or type(item)~='table' or item.id~=id
      or type(item.next)~='string' or type(item.previous)~='string'
      or type(s.ready[item.next])~='table' or s.ready[item.next].previous~=id
      or type(s.ready[item.previous])~='table' or s.ready[item.previous].next~=id then
      errors.raise('E_UNSUPPORTED','invalid retained ready links; source/queues retained')
    end
    result[#result+1]=item; id=item.next
  until id==head
  if #result~=s.ready_count then errors.raise('E_UNSUPPORTED','incomplete retained ready rotation; source/queues retained') end
  -- Advance independently of walking the complete round, including refusals.
  s.ready_head=s.ready[head].next
  return result
end
local function deadline_before(a,b)
  if type(a)~='table' or type(b)~='table' or type(a.id)~='string' or type(b.id)~='string'
    or not errors.integer(a.tick,0,9007199254740991) or not errors.integer(b.tick,0,9007199254740991) then
    errors.raise('E_UNSUPPORTED','invalid retained deadline; source/timers retained')
  end
  return a.tick<b.tick or a.tick==b.tick and a.id<b.id
end
local function deadline_peek(s)
  local item=s.deadlines[1]
  if item~=nil then
    deadline_before(item,item)
    if s.deadline_positions[item.id]~=1 then errors.raise('E_UNSUPPORTED','invalid retained deadline index; source/timers retained') end
  end
  return item
end
function M.next_timer() return deadline_peek(work_state()) end
local function deadline_swap(s,a,b)
  local h=s.deadlines; h[a],h[b]=h[b],h[a]
  s.deadline_positions[h[a].id]=a; s.deadline_positions[h[b].id]=b
end
local function deadline_fix(s,i)
  local h=s.deadlines
  while i>1 do
    local parent=math.floor(i/2)
    if not deadline_before(h[i],h[parent]) then break end
    deadline_swap(s,i,parent); i=parent
  end
  while i*2<=#h do
    local child=i*2
    if child<#h and deadline_before(h[child+1],h[child]) then child=child+1 end
    if not deadline_before(h[child],h[i]) then break end
    deadline_swap(s,i,child); i=child
  end
end
local function deadline_remove(s,id)
  local i=s.deadline_positions[id]
  if not i then return end
  if not errors.integer(i,1,#s.deadlines) or type(s.deadlines[i])~='table' or s.deadlines[i].id~=id then
    errors.raise('E_UNSUPPORTED','invalid retained deadline position; source/timers retained')
  end
  local h=s.deadlines; local last=table.remove(h)
  s.deadline_positions[id]=nil
  if i<=#h then h[i]=last; s.deadline_positions[last.id]=i; deadline_fix(s,i) end
end
local function deadline_put(s,item)
  deadline_before(item,item)
  local id=item.id; local i=s.deadline_positions[id]
  if i and (not errors.integer(i,1,#s.deadlines) or type(s.deadlines[i])~='table' or s.deadlines[i].id~=id) then
    errors.raise('E_UNSUPPORTED','invalid retained deadline position; data retained')
  end
  if not i then i=#s.deadlines+1; s.deadline_positions[id]=i end
  s.deadlines[i]=item; deadline_fix(s,i)
end
function M.timer_remove(id) return deadline_remove(work_state(),id) end
function M.timers_changed(rec)
  local s=work_state(); local tick
  if rec.status=='running' then
    for _,timer in pairs(rec.timers) do if not tick or timer.deadline<tick then tick=timer.deadline end end
  end
  if not tick then M.timer_remove(rec.id); return end
  deadline_put(s,{id=rec.id,generation=rec.generation,run_id=rec.run_id,tick=tick})
end
-- Fixed host lanes share the timer heap operations, not another dispatcher.
local clock_kinds={'physical','kv','art','editor','inspector','dashboard','loss','drone'}
function M.clocks_supported(s,pre_fleet)
  if type(s)~='table' or s.version~=1 then return false end
  for _,kind in ipairs(clock_kinds) do
    local clock=s[kind]
    if not (kind=='drone' and pre_fleet and clock==nil) and (type(clock)~='table'
      or type(clock.deadlines)~='table' or type(clock.deadline_positions)~='table') then return false end
  end
  return true
end
function M.maintenance_clock(kind)
  local s=work_state().due_work
  if type(s)~='table' or s.version~=1 then errors.raise('E_UNSUPPORTED','unsupported service deadlines; data retained') end
  local known=false; for _,name in ipairs(clock_kinds) do if kind==name then known=true; break end end
  local clock=known and s[kind]
  if type(clock)~='table' or type(clock.deadlines)~='table' or type(clock.deadline_positions)~='table' then
    errors.raise('E_UNSUPPORTED','unsupported service deadline lane; data retained')
  end
  return clock
end
function M.maintenance_next(kind)
  local item=deadline_peek(M.maintenance_clock(kind))
  if item and type(item.owner)~='table' then errors.raise('E_UNSUPPORTED','invalid service deadline owner; data retained') end
  return item
end
-- Scheduler readiness: no validation, no allocation; unknown shapes report due.
function M.clock_due(root,kind,tick)
  local s=type(root)=='table' and type(root.scheduler)=='table' and root.scheduler.due_work
  local clock=type(s)=='table' and s[kind]
  if type(clock)~='table' or type(clock.deadlines)~='table' then return true end
  local item=clock.deadlines[1]
  if item==nil then return false end
  return type(item)~='table' or type(item.tick)~='number' or item.tick<=tick
end
function M.maintenance_set(kind,id,owner,tick)
  assert(type(owner)=='table','service deadline owner required')
  deadline_put(M.maintenance_clock(kind),{id=id,owner=owner,generation=owner.generation,tick=tick})
end
function M.maintenance_remove(kind,id) return deadline_remove(M.maintenance_clock(kind),id) end
function M.initialize(root)
  if not M.scheduling_supported(root) then return end
  local existing=root.scheduler.due_work
  if existing~=nil then
    if root.fleet==nil and M.clocks_supported(existing,true) and existing.drone==nil then
      existing.drone={deadlines={},deadline_positions={}}
    end
    return
  end
  local s={version=1}; root.scheduler.due_work=s
  for _,kind in ipairs(clock_kinds) do s[kind]={deadlines={},deadline_positions={}} end
end

function M.ordered_insert(s,item,key)
  local i=#s.order+1; local value=key(item)
  while i>1 and key(s.order[i-1])>value do i=i-1 end
  if #s.order>0 and i<=s.cursor then s.cursor=s.cursor+1 end
  table.insert(s.order,i,item)
end
function M.ordered_remove(s,item)
  for i,entry in ipairs(s.order) do
    if entry==item then
      table.remove(s.order,i)
      if i<s.cursor then s.cursor=s.cursor-1 end
      if s.cursor>#s.order then s.cursor=1 end
      return
    end
  end
end
return M
