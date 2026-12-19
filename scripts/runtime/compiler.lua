local parse = require('vendor.phobos.parser')
local tokenize = require('vendor.phobos.tokenize')
local parser_errors = require('vendor.phobos.error_code_util')
local limits = require('scripts.runtime.limits')
local admission = require('scripts.runtime.admission')
local parsing = require('scripts.runtime.parse_admission')
local errors = require('scripts.runtime.errors')
local environment = require('scripts.runtime.environment')
local registry = require('scripts.registry')
local M = {}
-- Host-only, bounded, exact-source validation cache. No caller-owned plan or
-- executable closure is trusted. Replay every original charge, in order, so
-- warm/cold peers retain identical admission and partial-refusal behavior.
-- Keyed by mode, then by the source string itself: building a mode-prefixed copy of
-- a multi-kilobyte source on every dispatch only creates garbage.
local cache_slots=64 -- Eviction policy only; never limits the running population.
local cache,order={program={},shell={}},{}
local function plan_copy(p)
  local names={}; for k,v in pairs(p.handlers) do names[k]=v end
  return {compiler_version=p.compiler_version,api_version=p.api_version,source=p.source,
    generated=p.generated,handlers=names,nodes=p.nodes,mode=p.mode}
end
local globals = {}
for _, name in ipairs({'assert','error','ipairs','pairs','next','pcall','select','tonumber','tostring','type',
  'print','getmetatable','setmetatable','rawget','rawset','rawlen','rawequal','xpcall','unpack','_VERSION',
  'math','string','table','colors','colours','computer','peripheral'}) do globals[name] = true end

local function position(node)
  if not node then return 1,1 end
  local tok=node.function_token or node.return_token or node.op_token or node.open_token or node.local_token
    or node.while_token or node.repeat_token or node.for_token or node.do_token or node.break_token
    or node.if_token or node.semi_colon_token
  if node.line or tok then return node.line or tok.line or 1,node.column or tok.column or 1 end
  return position((node.lhs and node.lhs[1]) or node.ex or node.name or (node.ifs and node.ifs[1]))
end
local function reject(node, message, code)
  local err = errors.new(code or 'E_PROGRAM', message)
  err.line, err.column = position(node)
  error(err, 0)
end
local function identifier(name, node)
  if type(name) ~= 'string' or name == '_ENV' or name == '_G' or name:sub(1,4) == '__tc' then
    reject(node, 'forbidden binding')
  end
  return name
end
local function global(node)
  return node.node_type == 'index' and node.src_ex_did_not_exist
end

local forbidden={game=true,storage=true,script=true,remote=true,defines=true,settings=true,
  require=true,load=true,loadfile=true,dofile=true,debug=true,os=true,io=true,coroutine=true}
-- Declaration names cannot disguise either an approved API or an excluded
-- facility. Keep this separate from the Console's existing binding policy.
local declaration_reserved={print=true,rendering=true,loadstring=true,package=true,
  rawget=true,rawset=true,rawequal=true,rawlen=true,collectgarbage=true}
local function shell_name(name,node,write)
  identifier(name,node)
  if forbidden[name] or write and (globals[name] or name=='print') then reject(node,'unavailable shell global: '..name) end
  return name
end

local function validate(main,mode)
  local nodes,nesting=0,0
  local exports={}
  local expr,body,statement,func
  local function visit(n)
    parsing.enter(1)
    nodes,nesting=nodes+1,nesting+1
    if nesting>limits.source_nesting then reject(n,'source nesting exceeded','E_LIMIT') end
  end
  local function leave() nesting=nesting-1 end
  local function list(xs) for _,n in ipairs(xs or {}) do expr(n) end end
  function func(n)
    visit(n)
    for _,p in ipairs(n.params) do identifier(p.name,p) end
    body(n)
    leave()
  end
  function expr(n,literal)
    visit(n)
    local k=n.node_type
    if literal and k~='number' and k~='string' and k~='boolean'
      and not (k=='unop' and n.op=='-' and n.ex.node_type=='number')
      and not (literal=='value' and (k=='nil' or k=='constructor')) then
      reject(n,'literal configuration required')
    end
    if k=='number' then
      if not errors.finite(n.value) then reject(n,'nonfinite numeric literal') end
    elseif k=='string' or k=='nil' or k=='boolean' or k=='vararg' then
    elseif k=='local_ref' or k=='upval_ref' then identifier(n.name,n)
    elseif k=='index' then
      if global(n) then
        local name=identifier(n.suffix.value,n.suffix)
        if mode=='shell' then shell_name(name,n.suffix,false)
        elseif not globals[name] and not exports[name] then reject(n.suffix,'unavailable global: '..name) end
      else expr(n.ex); expr(n.suffix) end
    elseif k=='call' then
      expr(n.ex); list(n.args)
    elseif k=='func_proto' then func(n.func_def)
    elseif k=='constructor' then
      for _,field in ipairs(n.fields) do
        if field.type=='list' then expr(field.value,literal)
        elseif field.type=='rec' or field.type=='record' then expr(field.key,literal and 'key'); expr(field.value,literal)
        else reject(n,'unsupported constructor field: '..tostring(field.type)) end
      end
    elseif k=='unop' then
      if n.op~='not' and n.op~='-' and n.op~='#' then reject(n,'unsupported unary operator') end
      expr(n.ex)
    elseif k=='binop' then
      if n.op~='and' and n.op~='or' and n.op~='+' and n.op~='-' and n.op~='*' and n.op~='/'
        and n.op~='%' and n.op~='^' and n.op~='==' and n.op~='~=' and n.op~='<' and n.op~='>'
        and n.op~='<=' and n.op~='>=' then reject(n,'unsupported binary operator') end
      expr(n.left); expr(n.right)
    elseif k=='concat' then list(n.exp_list)
    else reject(n,'unsupported expression: '..tostring(k)) end
    leave()
  end
  local function target(lhs)
    if lhs.node_type=='local_ref' or lhs.node_type=='upval_ref' then identifier(lhs.name,lhs)
    elseif mode=='shell' and global(lhs) then shell_name(lhs.suffix.value,lhs.suffix,true)
    elseif lhs.node_type=='index' and not global(lhs) then expr(lhs.ex); expr(lhs.suffix)
    else reject(lhs,'global assignment is forbidden') end
  end
  function statement(n)
    visit(n)
    local k=n.node_type
    if k=='empty' or k=='breakstat' or k=='label' or k=='gotostat' then
    elseif k=='localstat' then
      for _,p in ipairs(n.lhs) do identifier(p.name,p) end
      list(n.rhs)
    elseif k=='localfunc' then identifier(n.name.name,n.name); func(n.func_def)
    elseif k=='funcstat' then target(n.name); func(n.func_def)
    elseif k=='assignment' then
      for _,lhs in ipairs(n.lhs) do target(lhs) end
      list(n.rhs)
    elseif k=='call' then expr(n)
    elseif k=='retstat' then list(n.exp_list)
    elseif k=='dostat' then body(n)
    elseif k=='whilestat' then expr(n.condition); body(n)
    elseif k=='repeatstat' then body(n); expr(n.condition)
    elseif k=='fornum' then
      identifier(n.var.name,n.var); expr(n.start); expr(n.stop)
      if n.step then expr(n.step) end
      body(n)
    elseif k=='forlist' then
      for _,p in ipairs(n.name_list) do identifier(p.name,p) end
      list(n.exp_list); body(n)
    elseif k=='ifstat' then
      for _,branch in ipairs(n.ifs) do expr(branch.condition); body(branch) end
      if n.elseblock then body(n.elseblock) end
    else reject(n,'unsupported statement: '..tostring(k)) end
    leave()
  end
  function body(scope)
    local stat=scope.body.first
    while stat do statement(stat); stat=stat.next end
  end
  if mode=='shell' then body(main); return exports,nodes end
  -- Discover exports without changing lexical order or consuming native locals.
  local seen={}
  local function declare(node)
    local name=identifier(node.value or node.name,node)
    parsing.enter(#name+1)
    if globals[name] or forbidden[name] or declaration_reserved[name] then reject(node,'reserved declaration name: '..name) end
    if seen[name] then reject(node,'duplicate declaration name: '..name) end
    seen[name]=true
    return name
  end
  local stat=main.body.first
  while stat do
    parsing.enter(1)
    local kind=stat.node_type
    if kind=='funcstat' and global(stat.name) and not stat.func_def.is_method then
      exports[declare(stat.name.suffix)]=true
    elseif kind=='localfunc' then declare(stat.name)
    elseif kind=='localstat' then
      for _,node in ipairs(stat.lhs) do declare(node) end
    elseif kind~='empty' then reject(stat,'expected a function or local literal declaration') end
    stat=stat.next
  end
  if not next(exports) then reject(main.body.first,'exported function required') end
  stat=main.body.first
  while stat do
    if stat.node_type=='funcstat' then visit(stat); func(stat.func_def); leave()
    elseif stat.node_type=='localstat' then
      visit(stat)
      for _,value in ipairs(stat.rhs or {}) do expr(value,'value') end
      leave()
    else statement(stat) end
    stat=stat.next
  end
  return exports,nodes
end

local function native_source(source,expression)
  if source:sub(1,3)=='\239\187\191' then source=source:sub(4) end
  if source:sub(1,1)=='#' then source=source:gsub('^[^\n]*','') end
  return expression and 'return '..source or source
end

-- Keep the private plan, not the parser charge vector, until the run builds its scaffold.
local scaffolds={}
function M.activated(owner)
  local source=owner.active.source
  local proof=cache.program[source]
  if proof then
    scaffolds[owner.id]={rec=owner,run_id=owner.run_id,generation=owner.generation,source=source,
      plan=proof.plan,cost=proof.charges.total}
  end
end
local function reusable(owner,source)
  local entry=scaffolds[owner.id]
  if entry and entry.rec==owner and entry.run_id==owner.run_id and entry.generation==owner.generation
    and entry.source==source then return entry end
end
function M.compile(source, context, mode, owner)
  if mode~=nil and mode~='shell' then return nil,errors.new('E_ARGUMENT','unknown compiler mode') end
  if type(source) ~= 'string' then return nil, errors.new('E_ARGUMENT','source must be a string') end
  if #source > limits.source_bytes then return nil, errors.new('E_LIMIT','source byte limit exceeded') end
  local entries=cache[mode or 'program']
  local retained=entries[source]
  -- On a short budget the parser must reproduce the exact cold refusal prefix.
  local entry=not retained and not mode and owner and reusable(owner,source)
  if entry and entry.plan and (not context or admission.try_compile(context,entry.cost)) then
    return plan_copy(entry.plan)
  end
  local charges=not retained and {} or nil
  local expression_source=false
  parsing.begin(context,charges)
  local ok, plan = pcall(function()
    if retained then
      if context and not admission.replay_compile(context,retained.charges) then
        errors.raise('E_BUDGET','source compilation work exhausted')
      end
      return plan_copy(retained.plan)
    end
    parsing.enter(#source * 2 + 1)
    -- Keep original EOF coordinates for both Console parse attempts.
    local iter,state,index = tokenize(source,'@computer')
    while true do
      local tok; index,tok = iter(state,index)
      if not tok or tok.token_type == 'eof' then break end
    end
    local main, diagnostics, expression
    if mode=='shell' then
      main,diagnostics=parse('return '..source,'@computer')
      expression=#diagnostics==0
      if not expression then main,diagnostics=parse(source,'@computer') end
    else main,diagnostics=parse(source,'@computer') end
    if #diagnostics > 0 then
      local d = diagnostics[1]
      local e = errors.new('E_PROGRAM',parser_errors.get_message(d))
      -- Phobos's synthetic EOF token has no coordinates. Reuse the already
      -- admitted original tokenizer's final position, not the expression prefix.
      e.line = d.start_position and d.start_position.line or state.line
      e.column = d.start_position and d.start_position.column or #source+1-state.line_offset
      error(e,0)
    end
    expression_source=expression==true
    local names,nodes=validate(main,mode)
    parsing.enter(#source+(expression and 7 or 0))
    local generated=native_source(source,expression)
    -- Syntax verification does not execute the declaration document or command.
    local factory, diagnostic = load(generated,'@computer','t',{})
    if not factory then
      local problem=errors.new('E_PROGRAM','native syntax: '..diagnostic:gsub('computer:%d+: ',''))
      problem.line=tonumber(diagnostic:match('computer:(%d+):')) or 1
      problem.column=1
      error(problem,0)
    end
    return {compiler_version=limits.compiler_version, api_version=1, source=source,
      generated=generated, handlers=names, nodes=nodes,mode=mode}
  end)
  parsing.finish()
  if not ok then
    if type(plan) ~= 'table' then plan = errors.new('E_PROGRAM',tostring(plan)) end
    if expression_source and plan.line==1 and type(plan.column)=='number' then plan.column=math.max(1,plan.column-7) end
    return nil,plan
  end
  if charges and not charges.overflow then
    if #order>=cache_slots then local old=table.remove(order,1); old[1][old[2]]=nil end
    entries[source]={plan=plan_copy(plan),charges=charges}; order[#order+1]={entries,source}
  end
  return plan
end

function M.same_handlers(left,right)
  if type(left)~='table' or getmetatable(left) then return false end
  for name,value in pairs(left) do if value~=true or right[name]~=true then return false end end
  for name in pairs(right) do if left[name]~=true then return false end end
  return true
end
-- Process-local host scaffolding for one computer run. Guest-invisible and never
-- saved: charges depend only on saved state and every bind re-runs the program's declarations,
-- so a peer with a cold cache (late join, reload) observes the same effects and refusals.
registry.register_cleanup('runtime-scaffold',function(rec) scaffolds[rec.id]=nil end)
local function scaffold(owner,plan,services)
  local entry=reusable(owner,plan.source); if entry and entry.env then return entry end
  local frame={}
  return {rec=owner,run_id=owner.run_id,generation=owner.generation,source=plan.source,frame=frame,
    env=environment.new(nil,function(guard) return services(guard,frame) end)}
end
function M.run(plan, name, event, services, context, circuit, before, owner)
  if registry.suspended() then return false,errors.new('E_UNSUPPORTED','Recovery Mode prevents execution') end
  if type(plan) ~= 'table' or plan.mode~=nil or plan.compiler_version ~= limits.compiler_version or plan.api_version ~= 1 then
    return false,errors.new('E_PROGRAM','unsupported compiler/API version; source retained')
  end
  if before then admission.begin_preparation(context) end
  local function failure(problem,control)
    if before and admission.finish_preparation(context) then control='defer' end
    return false,problem,control
  end
  -- A run pays compilation once; the saved marker, not process caches, decides, so every peer agrees.
  local paid=owner~=nil and owner.compile_paid==owner.run_id
  -- Saved/caller-generated text is never executed. A paid run's scaffold holds the handler set and
  -- chunk that this process validated for this exact source; every other callback validates here.
  local held=paid and type(services)=='function' and reusable(owner,plan.source)
  local executable,diagnostic
  if held and held.factory then executable=held
  else executable,diagnostic = M.compile(plan.source,not paid and context or nil,nil,owner) end
  if not executable then return failure(diagnostic) end
  if plan.storage_version~=nil and not M.same_handlers(plan.handlers,executable.handlers) then
    return failure(errors.new('E_UNSUPPORTED','invalid retained exports; source/data retained'))
  end
  if not executable.handlers[name] then return failure(errors.new('E_NOT_FOUND','handler not declared')) end
  -- Admission depends only on saved state, never on executable cache/process history.
  if not paid then
    if not admission.reserve(context,'compile',#executable.generated + executable.nodes + 1) then
      return failure(errors.new('E_BUDGET','handler reconstruction refused'))
    end
    if owner then owner.compile_paid=owner.run_id end
  end
  local env,entry
  if owner and type(services)=='function' then
    entry=scaffold(owner,plan,services); entry.frame.tick=context.tick; env=entry.env
  else env=environment.new(context,services) end
  local ok,result = pcall(function()
    if entry then
      if not entry.built then env.initialize(); entry.built=true; scaffolds[owner.id]=entry end
      env.bind(context)
    else env.initialize() end
    -- A scaffold keeps one env.globals and one source, so its loaded chunk is reusable:
    -- running it again still creates fresh guest closures and locals (_ENV is unassignable).
    local factory=entry and entry.factory
    if not factory then
      local diagnostic
      factory,diagnostic=load(executable.generated,'@computer','t',env.globals)
      if not factory then errors.raise('E_PROGRAM',diagnostic) end
      if entry then entry.factory,entry.handlers=factory,executable.handlers end
    end
    local handlers=env.construct(factory,executable.handlers)
    local input=circuit and event or env.snapshot(event)
    if before then before(input,env); admission.start(context) end
    return env.execute(handlers[name],input)
  end)
  -- Publish admitted program output on every exit, before any fault/stop entry.
  env.flush_output()
  env.close()
  if not ok then return failure(env.diagnostic(result),env.stop_requested() and 'stop' or nil) end
  return true
end
return M
