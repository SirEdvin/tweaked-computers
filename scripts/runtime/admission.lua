local limits = require('scripts.runtime.limits')
local errors = require('scripts.runtime.errors')
local guest_max=require('scripts.runtime.budget-settings').guest_max
local M = {}
-- This plain ledger is owned by the synchronized scheduler, never by a guest/cache.
function M.new()
  return {version = 2, tick = -1, total = 0, machines = {}}
end
local function plain(value) return type(value)=='table' and getmetatable(value)==nil end
function M.valid_header(ledger)
  return plain(ledger) and ledger.version==2 and errors.integer(ledger.tick,-1,9007199254740991)
    and errors.integer(ledger.total,0,guest_max*2) and plain(ledger.machines)
    and (ledger.closed==nil and ledger.total<=guest_max or errors.integer(ledger.closed,1,guest_max)
      and ledger.closed<=ledger.total and ledger.total-ledger.closed<=guest_max)
end
function M.valid(ledger)
  if not M.valid_header(ledger) then return false end
  local total,seen=0,{}
  for id,machine in pairs(ledger.machines) do
    if type(id)~='string' or #id==0 or not plain(machine)
      or seen[machine] or not errors.integer(machine.work,0,guest_max*2)
      or not errors.integer(machine.compile,0,1000000000) or machine.allocations~=nil then return false end
    seen[machine]=true
    total=total+machine.work+machine.compile
  end
  return total<=ledger.total
end
function M.context(ledger, id, tick)
  assert(ledger.version == 2, 'unsupported admission ledger')
  assert(type(id) == 'string' and #id > 0, 'invalid admission identity')
  assert(errors.integer(tick, 0, 9007199254740991), 'invalid admission tick')
  assert(tick >= ledger.tick, 'admission clock moved backwards')
  if tick > ledger.tick then
    ledger.tick, ledger.total, ledger.machines, ledger.closed = tick, 0, {}, nil
  end
  local machine = ledger.machines[id]
  if not machine then
    machine = {work = 0, compile = 0}
    ledger.machines[id] = machine
  end
  assert(plain(machine) and errors.integer(machine.work,0,guest_max*2)
    and errors.integer(machine.compile,0,1000000000) and machine.allocations==nil,'invalid admission record')
  return {ledger = ledger, machine = machine, tick = tick, id = id}
end
-- A live decrease cannot reuse maintenance credits already spent this tick.
function M.host_ceiling(ledger,tick)
  if ledger.tick==tick and ledger.closed then return 0 end
  local s=ledger.maintenance
  local spent=s and s.maintenance_tick==tick and s.maintenance_spent or 0
  return math.max(0,limits.host_work_per_tick-math.max(limits.maintenance_work_per_tick,spent))
end
local function current(ctx)
  assert(ctx.ledger.version==2 and ctx.tick==ctx.ledger.tick
    and ctx.ledger.machines[ctx.id]==ctx.machine,'stale admission context')
end
function M.begin_preparation(ctx)
  current(ctx)
  assert(not ctx.preparation and not ctx.remaining,'nested preparation')
  ctx.preparation={total=ctx.ledger.total,compile=ctx.machine.compile}
end
function M.finish_preparation(ctx)
  local preparation=ctx.preparation
  ctx.preparation=nil
  return preparation and preparation.deferred or false
end
local function refused(ctx,kind,amount)
  local preparation=ctx.preparation
  if preparation then
    preparation.deferred=ctx.ledger.total-preparation.total+amount<=M.host_ceiling(ctx.ledger,ctx.tick)
      and (kind~='compile' or ctx.machine.compile-preparation.compile+amount<=limits.compile_work)
  end
  return false
end
-- Only the consume-before-entry path can grant an invocation allowance.
function M.start(ctx)
  current(ctx)
  assert(ctx.preparation and not ctx.preparation.deferred and not ctx.remaining)
  ctx.preparation=nil
  ctx.remaining=limits.host_work_per_tick-limits.maintenance_work_per_tick
  ctx.threshold=M.host_ceiling(ctx.ledger,ctx.tick)
  if ctx.ledger.total>=ctx.threshold then ctx.ledger.closed=ctx.threshold end
end
local function available(ctx)
  if ctx.remaining then return ctx.remaining end
  local ledger=ctx.ledger
  return math.max(0,M.host_ceiling(ledger,ctx.tick)-ledger.total)
end
local function debit(ctx,kind,n)
  local ledger,machine=ctx.ledger,ctx.machine
  machine[kind]=machine[kind]+n
  ledger.total=ledger.total+n
  if ctx.remaining then
    ctx.remaining=ctx.remaining-n
    if ledger.total>=ctx.threshold then ledger.closed=ctx.threshold end
  end
end
function M.reserve(ctx,kind,amount)
  assert(errors.integer(amount,0,1000000000),'invalid work reservation')
  current(ctx)
  assert(kind=='work' or kind=='compile','unknown admission kind')
  if kind=='compile' and ctx.machine.compile+amount>limits.compile_work
    or amount>available(ctx) then return refused(ctx,kind,amount) end
  debit(ctx,kind,amount)
  return true
end
function M.bind(ctx)
  current(ctx)
  return function(n)
    if n~=1 and not (type(n)=='number' and n%1==0 and n>=0 and n<=1000000000) then error('invalid work reservation',0) end
    current(ctx)
    if n>available(ctx) then return refused(ctx,'work',n) end
    debit(ctx,'work',n)
    return true
  end
end
-- Private host traces only. Refusal retains the exact accepted charge prefix.
local function replay(ctx,kind,ceiling,charges)
  current(ctx)
  local available=math.max(0,math.min(ceiling-ctx.machine[kind],available(ctx)))
  local accepted,refusal=charges.total
  if accepted>available then
    accepted=0
    for _,cost in ipairs(charges) do
      if accepted+cost>available then refusal=cost; break end
      accepted=accepted+cost
    end
  end
  debit(ctx,kind,accepted)
  if refusal then return refused(ctx,kind,refusal) end
  return charges.total<=available
end
-- A summary has no refusal prefix. Leave both the ledger and preparation untouched on a miss.
function M.try_compile(ctx,total)
  if ctx.machine.compile+total>limits.compile_work or total>available(ctx) then return false end
  return M.reserve(ctx,'compile',total)
end
function M.replay_compile(ctx,charges) return replay(ctx,'compile',limits.compile_work,charges) end
function M.replay_work(ctx,charges) return replay(ctx,'work',math.huge,charges) end
return M
