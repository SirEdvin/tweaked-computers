-- Host-only execution identity. Never forge a running computer to borrow APIs.
local registry=require('scripts.registry')
local errors=require('scripts.runtime.errors')
local M={}
local cleanup={}
local physical_available
function M.register_availability(fn) assert(not physical_available); physical_available=fn end
function M.available(c)
  if not registry.supported(registry.get()) or not c or registry.record(c.id)~=c or not c.body.valid then return false end
  return not c.physical_version or physical_available and physical_available(c) or false
end
function M.program(c) return {kind='program',id=c.run_id} end
function M.shell(c) return {kind='shell',id=c.shell and c.shell.id} end
function M.live(c,p)
  if not c or registry.record(c.id)~=c or not c.body.valid then return false end
  if p.kind=='program' then return c.status=='running' and c.run_id==p.id end
  return p.kind=='shell' and c.shell and c.shell.version==1 and c.shell.id==p.id
end
function M.check(c,p)
  if not M.live(c,p) or not M.available(c) then errors.raise('E_NOT_FOUND','execution owner no longer active or physically valid') end
end
-- Private, invocation-local proof; every unclassified host boundary invalidates it.
function M.proof(c,p)
  local owner={kind=p.kind,id=p.id}
  local id,body,generation,force,surface=c.id,c.body,c.generation,c.force_index,c.surface_index
  local valid=false
  local function check()
    if c.id~=id or c.body~=body or c.generation~=generation or c.force_index~=force or c.surface_index~=surface
      or not registry.supported(registry.get()) or not M.live(c,owner) then
      errors.raise('E_NOT_FOUND','execution owner no longer active or physically valid')
    end
    if not valid then M.check(c,owner); valid=true end
  end
  check()
  return check,function() valid=false end
end
function M.owner(c,p,wire,path)
  return {computer_id=c.id,kind=p.kind,run_id=p.id,wire=wire,path=path}
end
function M.matches(owner,c,p)
  return type(owner)=='table' and owner.computer_id==c.id and (owner.kind or 'program')==p.kind and owner.run_id==p.id
end
function M.selection(c,p)
  if p.kind=='shell' then return c.shell end
  return c
end
function M.register_cleanup(name,fn) assert(not cleanup[name]); cleanup[name]=fn end
function M.cleanup(c,p,reason)
  local names={}; for name in pairs(cleanup) do names[#names+1]=name end; table.sort(names)
  local failed=false
  for _,name in ipairs(names) do if not pcall(cleanup[name],c,p,reason) then failed=true end end
  return not failed
end
-- Retry only the failed identities. Never rebuild a bank or retire a run.
function M.suspend(root,retry)
  local failures={}
  for _,id in ipairs(retry or root.order) do
    local c=root.computers[id]
    if c then
      local owned=root.output_owners.computers[id]
      local ok=true
      if c.run_id and (owned or c.monitor_sync or retry) then ok=M.cleanup(c,M.program(c),'recovery') end
      if type(c.shell)=='table' and (owned or c.shell.monitor_sync or retry) then
        ok=M.cleanup(c,M.shell(c),'recovery') and ok
      end
      if not ok then failures[#failures+1]=id end
      if root.logic_observers.computers[id] then c.needs_input_resync=true end
    end
  end
  root.recovery_failure=failures[1] and failures or nil
end
registry.register_initializer('zz-recovery',function(root)
  if registry.recovery then M.suspend(root) end
end)
return M
