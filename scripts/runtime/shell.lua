-- Save-backed scratch values and ordered ingress; no continuations or replay.
local registry=require('scripts.registry')
local runtime=require('scripts.runtime.computer')
local compiler=require('scripts.runtime.compiler')
local environment=require('scripts.runtime.environment')
local values=require('scripts.runtime.shell-values')
local principal=require('scripts.runtime.principal')
local admission=require('scripts.runtime.admission')
local limits=require('scripts.runtime.limits')
local errors=require('scripts.runtime.errors')
local M={}
local authorize
function M.register_authority(fn) assert(not authorize); authorize=fn end
-- Source, owning session, three numeric identities and one record header.
local function pending_size(source,session) return #source+#session+40 end
local function supported(s)
  if type(s)~='table' or getmetatable(s) or s.version~=1 or type(s.id)~='string' or #s.id==0 or #s.id>128
    or type(s.pending)~='table' or getmetatable(s.pending) or not errors.integer(s.pending_bytes,0,limits.shell_pending_bytes) then return false end
  local count,bytes=0,0
  for k,item in pairs(s.pending) do
    count=count+1
    if not errors.integer(k,1,9007199254740991)
      or type(item)~='table' or getmetatable(item) or type(item.source)~='string' or #item.source>limits.shell_source_bytes
      or not errors.integer(item.id,1,9007199254740991) or not errors.integer(item.player,1,9007199254740991)
      or not errors.integer(item.token,1,9007199254740991) or type(item.session)~='string' or #item.session>128 then return false end
    if item.source:find('[\r\n]') or not item.source:find('%S') then return false end
    bytes=bytes+pending_size(item.source,item.session)
    if bytes>limits.shell_pending_bytes then return false end
  end
  for i=1,count do if s.pending[i]==nil then return false end end
  return bytes==s.pending_bytes
end
function M.session(rec)
  if rec.shell and not supported(rec.shell) then errors.raise('E_UNSUPPORTED','unknown shell schema; data retained') end
  return rec.shell
end
local function log(rec,id,kind,text,tick,spend)
  local prefix='Shell #'..tostring(id)..' '..kind..': '
  if #prefix+#text+runtime.log_overhead>limits.console_bytes then errors.raise('E_LIMIT','shell console entry too large') end
  runtime.log(rec,prefix..text,tick,spend)
end
function M.reset(rec,reason)
  if not rec.shell then return true end
  if not supported(rec.shell) then
    if reason=='activation' or reason=='stop' then return true end -- Preserve unknown data, never block compatible programs.
    errors.raise('E_UNSUPPORTED','unknown shell schema; data retained')
  end
  if not principal.cleanup(rec,principal.shell(rec),reason or 'reset') then return false end
  rec.shell=nil
  registry.ready_changed(rec)
  return true
end
function M.submit(rec,source,player,token,tick,expected)
  if registry.suspended() then errors.raise('E_UNSUPPORTED','Recovery Mode prevents execution') end
  if type(source)~='string' or #source>limits.shell_source_bytes or source:find('[\r\n]') then
    errors.raise('E_ARGUMENT','one line of at most '..limits.shell_source_bytes..' bytes required')
  end
  if not source:find('%S') then return false end
  local s=M.session(rec)
  if expected~=(s and s.id or false) then errors.raise('E_BUSY','shell session changed; review before submitting') end
  if not principal.available(rec) then errors.raise('E_UNREACHABLE','computer is physically unavailable') end
  if not authorize or not authorize(rec,player,token) then errors.raise('E_UNREACHABLE','opened Console authority required') end
  local session=s and s.id or rec.id..'/shell-'..string.format('%.0f',registry.get().next_sequence)
  local size=pending_size(source,session)
  if (s and s.pending_bytes or 0)+size>limits.shell_pending_bytes then errors.raise('E_CAPACITY','shell queue full; draft retained') end
  local ctx=runtime.context(rec,tick)
  if not admission.reserve(ctx,'work',size+limits.registry_entries+(s and #s.pending or 0)+128) then errors.raise('E_BUDGET','shell ingress deferred; draft retained') end
  if not s then
    local count=0
    for _,c in pairs(registry.get().computers) do if c.shell then count=count+1 end end
    if count>=limits.shell_sessions then errors.raise('E_CAPACITY','retained shell session capacity; reset an unused shell') end
    registry.sequence()
    s={version=1,id=session,pending={},pending_bytes=0}
    rec.shell=s
  end
  local id=registry.sequence()
  s.pending[#s.pending+1]={source=source,id=id,player=player,token=token,session=s.id}
  s.pending_bytes=s.pending_bytes+size
  s.status='Queued #'..string.format('%.0f',id)
  registry.ready_changed(rec)
  return id
end
function M.waiting(rec)
  return supported(rec.shell) and #rec.shell.pending>0
end
function M.evaluate(rec,source,tick,command,before,overhead)
  if registry.suspended() then return false,errors.new('E_UNSUPPORTED','Recovery Mode prevents execution') end
  local s=M.session(rec); local ctx=runtime.context(rec,tick)
  if before then admission.begin_preparation(ctx) end
  local function failure(problem)
    local deferred=before and admission.finish_preparation(ctx)
    return false,problem,deferred and 'defer' or nil
  end
  if overhead and not admission.reserve(ctx,'work',overhead) then
    return failure(errors.new('E_BUDGET','shell command overhead refused; no source executed'))
  end
  local plan,diagnostic=compiler.compile(source,ctx,'shell')
  if not plan then return failure(diagnostic) end
  if not admission.reserve(ctx,'compile',#plan.generated+plan.nodes+1) then return failure(errors.new('E_BUDGET','shell reconstruction refused')) end
  local execution=principal.shell(rec)
  local guard
  local shell={output=function(text) log(rec,command,'output',text,tick,guard.spend) end}
  guard=environment.new(ctx,function(g)
    local services=runtime.services(rec,tick,g,execution,'Shell #'..tostring(command)..' output: ')
    services.computer.log=function(text) log(rec,command,'output',text,tick,g.spend) end
    return services
  end,shell)
  local started=false
  local ok,result=pcall(function()
    guard.initialize()
    shell.root=values.decode(s.values,guard)
    local factory,problem=load(plan.generated,'@computer','t',guard.globals)
    if not factory then errors.raise('E_PROGRAM',problem) end
    if before then before(); admission.start(ctx) end
    started=true
    local tuple=table.pack(guard.execute(factory))
    guard.format_results(tuple)
    local graph=values.encode(shell.root,guard)
    guard.check()
    guard.check_owner()
    s.values=graph -- Single publication; earlier real API effects are not rolled back.
  end)
  guard.close()
  if not ok then
    diagnostic=guard.diagnostic(result)
    if started and not principal.cleanup(rec,execution,'shell_failure') then diagnostic=errors.new('E_ENGINE','shell resource cleanup failed; committed values retained') end
    return failure(diagnostic)
  end
  return true
end
function M.dispatch(rec,tick)
  if registry.suspended() then return false end
  local s=M.session(rec)
  if not M.waiting(rec) or rec.last_dispatch_tick==tick then return false end
  local item=s.pending[1]
  local admitted,ctx=pcall(runtime.context,rec,tick)
  if not admitted then
    if type(ctx)=='table' and ctx.code=='E_BUSY' then return false end
    s.status='Shell admission unavailable; pending source retained'
    return false
  end
  -- Prepay echo, one bounded recovery diagnostic and exact-principal teardown
  -- before any command effect. Traversal/serialization also charge before each
  -- bounded operation; a refusal can never publish a partial value graph.
  local overhead=#s.pending+#item.source+(#rec.logs+2)*6+8+#registry.get().order*4+4096
  local function consume()
    rec.last_dispatch_tick=tick
    table.remove(s.pending,1); s.pending_bytes=s.pending_bytes-pending_size(item.source,item.session)
    registry.ready_changed(rec)
  end
  local valid=principal.available(rec) and item.session==s.id and authorize and authorize(rec,item.player,item.token)
  if not valid then
    admission.reserve(ctx,'work',overhead)
    consume()
    s.status='Canceled #'..item.id..': Console authority changed'
    log(rec,item.id,'canceled','Console authority changed',tick); return true
  end
  local function begin()
    consume()
    log(rec,item.id,'player '..item.player,item.source,tick)
  end
  local ok,problem,control=M.evaluate(rec,item.source,tick,item.id,begin,overhead)
  if control=='defer' then return false end
  if rec.last_dispatch_tick~=tick then begin() end
  s.status=(ok and 'Completed #' or 'Failed #')..item.id
  s.diagnostic=problem
  if not ok then
    log(rec,item.id,'error',(problem.code or 'E_PROGRAM')..': '..(problem.message or 'command failed')..' | '..(problem.line or 1)..':'..(problem.column or 1),tick)
  end
  return true
end
runtime.register_shell_lifecycle(M.reset)
registry.register_cleanup('shell-safety',function(rec,run,reason)
  if rec.kind~='computer' or not supported(rec.shell) then return end
  if reason=='fault' or reason=='stop' or reason=='activation' then return end
  local s=rec.shell
  if #s.pending>0 then s.status='Canceled pending commands: '..reason end
  s.pending={}; s.pending_bytes=0
  registry.ready_changed(rec)
  if not principal.cleanup(rec,principal.shell(rec),reason) then error('shell cleanup failed',0) end
end)
return M
