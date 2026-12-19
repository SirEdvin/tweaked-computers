-- Exact-source cache must not change credits, partial refusal or trust caller data.
local compiler=require('scripts.runtime.compiler')
local admission=require('scripts.runtime.admission')
local limits=require('scripts.runtime.limits')
local M={}
local source='function start(e) local t={1,2,3}; for i,v in ipairs(t) do assert(i==v) end end'
local serial=0
local function evict()
  for i=1,65 do
    serial=serial+1
    local text='function start(e) local n='..serial..' end'
    local ctx=admission.context(admission.new(),'evict',0)
    assert(compiler.compile(text,ctx))
    assert(compiler.compile('return '..serial,ctx,'shell'))
  end
end
local function context(remaining,shared)
  local ctx=admission.context(admission.new(),'comparison',0)
  ctx.machine.compile=limits.compile_work-remaining
  ctx.ledger.total=shared and limits.host_work_per_tick-limits.maintenance_work_per_tick-shared or ctx.machine.compile
  return ctx
end
-- Forward real admission while observing individual accepted charges. Warm
-- replay may batch the reservation, but must accept the identical cold prefix.
local function observed(text,ctx,mode,owner)
  local reserve,replay=admission.reserve,admission.replay_compile
  local prefix,used_replay={},false
  admission.reserve=function(c,kind,n)
    local ok=reserve(c,kind,n)
    if c==ctx and kind=='compile' and ok then prefix[#prefix+1]=n end
    return ok
  end
  admission.replay_compile=function(c,charges)
    if c==ctx then
      used_replay=true
      local available=math.min(limits.compile_work-c.machine.compile,
        limits.host_work_per_tick-limits.maintenance_work_per_tick-c.ledger.total)
      local spent=0
      for _,n in ipairs(charges) do
        if spent+n>available then break end
        prefix[#prefix+1]=n; spent=spent+n
      end
    end
    return replay(c,charges)
  end
  local ok,plan,problem=pcall(compiler.compile,text,ctx,mode,owner)
  admission.reserve,admission.replay_compile=reserve,replay
  assert(ok,plan)
  return plan,problem,table.concat(prefix,','),used_replay
end
function M.run()
  local count=0
  for _,available in ipairs({0,1,2,#source*2,#source*2+1,500,1000,2000,limits.compile_work}) do
    assert(compiler.compile(source,admission.context(admission.new(),'warm-up',0)))
    local warm=context(available); local a,ae=compiler.compile(source,warm)
    evict()
    local cold=context(available); local b,be=compiler.compile(source,cold)
    assert(not not a==not not b and (not ae or ae.code==be.code and ae.message==be.message))
    assert(warm.machine.compile==cold.machine.compile and warm.ledger.total==cold.ledger.total,'cache changed partial compilation spending')
    count=count+1
  end
  for _,available in ipairs({0,1,100,1000}) do
    assert(compiler.compile(source,admission.context(admission.new(),'warm-up',0)))
    local warm=context(limits.compile_work,available); local a,ae=compiler.compile(source,warm)
    evict(); local cold=context(limits.compile_work,available); local b,be=compiler.compile(source,cold)
    assert(not a and not b and ae.code=='E_BUDGET' and be.code==ae.code)
    assert(warm.machine.compile==cold.machine.compile and warm.ledger.total==cold.ledger.total)
    count=count+1
  end
  local ctx=admission.context(admission.new(),'mutation',0)
  local plan=assert(compiler.compile(source,ctx))
  plan.handlers.start=nil; plan.generated='error("caller executable trusted")'; plan.nodes=-1
  local ok,problem=compiler.run(plan,'start',{}, {},ctx)
  assert(ok,problem and problem.message)
  local safe=assert(compiler.compile(source,admission.context(admission.new(),'readback',0)))
  assert(safe.handlers.start and safe.generated~='error("caller executable trusted")' and safe.nodes>0)
  for _,text in ipairs({'false','x=5; local y=6','return {answer=false}'}) do
    for _,available in ipairs({0,1,100,1000,limits.compile_work}) do
      assert(compiler.compile(text,admission.context(admission.new(),'shell-warm',0),'shell'))
      local warm=context(available); local a,ae=compiler.compile(text,warm,'shell')
      evict()
      local cold=context(available); local b,be=compiler.compile(text,cold,'shell')
      assert(not not a==not not b and (not ae or ae.code==be.code and ae.message==be.message))
      assert(warm.machine.compile==cold.machine.compile and warm.ledger.total==cold.ledger.total,'shell fallback cache changed charges')
      count=count+1
    end
  end
  local text='function idle() end'
  local program=assert(compiler.compile(text,admission.context(admission.new(),'mode-program',0)))
  local shell=assert(compiler.compile(text,admission.context(admission.new(),'mode-shell',0),'shell'))
  assert(program.mode==nil and shell.mode=='shell' and program.handlers.idle and next(shell.handlers)==nil,'compiler modes shared an executable proof')
  assert(not compiler.compile('x=5',admission.context(admission.new(),'program-only',0)))
  local declaration=[[
local function increment(n) return n+1 end
function start(e) assert(sample(false,nil,3)==4) end
function sample(a,b,n) assert(a==false and b==nil); return increment(n) end
]]
  local measured=context(limits.compile_work)
  assert(compiler.compile(declaration,measured))
  local cost=measured.machine.compile
  local owner={id='comparison',run_id='first',generation=1,active={source=declaration}}
  compiler.activated(owner)
  local successes,refusals,partial=0,0,0
  for _,shared in ipairs({false,true}) do
    for _,available in ipairs({0,1,#declaration*2,#declaration*2+1,1000,cost-1,cost,cost+1,limits.compile_work}) do
      assert(compiler.compile(declaration,admission.context(admission.new(),'declaration-warm',0)))
      local warm=context(shared and limits.compile_work or available,shared and available or nil)
      admission.begin_preparation(warm)
      local a,ae,ap,replayed=observed(declaration,warm)
      local deferred=admission.finish_preparation(warm)
      assert(replayed,'warm declaration proof was not cached')
      evict()
      local active=context(shared and limits.compile_work or available,shared and available or nil)
      admission.begin_preparation(active)
      local plan,problem,prefix=observed(declaration,active,nil,owner)
      assert(admission.finish_preparation(active)==deferred and active.ledger.total==warm.ledger.total
        and active.machine.compile==warm.machine.compile,'activated proof changed admission')
      assert(plan and a or ae and problem and problem.code==ae.code and prefix==ap,'activated proof changed refusal prefix')
      local cold=context(shared and limits.compile_work or available,shared and available or nil)
      admission.begin_preparation(cold)
      local b,be,bp,cached=observed(declaration,cold)
      assert(admission.finish_preparation(cold)==deferred and deferred==not not ae,'cache changed preparation deferral')
      assert(not cached,'eviction did not remove declaration proof')
      assert(not not a==not not b and (not ae or ae.code==be.code and ae.message==be.message))
      assert(ap==bp,'cache changed accepted declaration charge prefix')
      assert(warm.machine.compile==cold.machine.compile and warm.ledger.total==cold.ledger.total)
      if a then successes=successes+1 else
        assert(ae.code=='E_BUDGET'); refusals=refusals+1
        if ap~='' then partial=partial+1 end
      end
      count=count+1
    end
  end
  assert(successes>0 and refusals>0 and partial>0)
  local compile_limit=limits.compile_work
  for _,ceiling in ipairs({1,1000,cost-1}) do
    assert(compiler.compile(declaration,admission.context(admission.new(),'fresh-warm',0)))
    limits.compile_work=ceiling
    local warm=context(ceiling); admission.begin_preparation(warm)
    local a,ae,ap=observed(declaration,warm)
    assert(not a and ae.code=='E_BUDGET' and not admission.finish_preparation(warm))
    limits.compile_work=compile_limit; evict(); limits.compile_work=ceiling
    local cold=context(ceiling); admission.begin_preparation(cold)
    local b,be,bp=observed(declaration,cold)
    limits.compile_work=compile_limit
    assert(not b and be.code==ae.code and not admission.finish_preparation(cold))
    assert(ap==bp and warm.machine.compile==cold.machine.compile and warm.ledger.total==cold.ledger.total)
    count=count+1
  end
  local mutable=assert(compiler.compile(declaration,admission.context(admission.new(),'declaration-mutation',0)))
  mutable.handlers.start=nil; mutable.handlers.injected=true
  mutable.generated='error("caller executable trusted")'; mutable.nodes=-1
  local ran,problem=compiler.run(mutable,'start',{}, {},admission.context(admission.new(),'declaration-run',0))
  assert(ran,problem and problem.message)
  local safe_declaration=assert(compiler.compile(declaration,admission.context(admission.new(),'declaration-readback',0)))
  assert(safe_declaration.source==declaration and safe_declaration.handlers.start and safe_declaration.handlers.sample
    and not safe_declaration.handlers.increment and not safe_declaration.handlers.injected
    and safe_declaration.nodes>0 and safe_declaration.generated~=mutable.generated)
  ran,problem=compiler.run(mutable,'injected',{}, {},admission.context(admission.new(),'injected',0))
  assert(not ran and problem.code=='E_NOT_FOUND')
  -- The same valid document has distinct program/shell semantics. Neither the
  -- cache nor caller mutations may turn shell global writes into exports.
  local shell_declaration=assert(compiler.compile(declaration,admission.context(admission.new(),'declaration-shell',0),'shell'))
  assert(shell_declaration.mode=='shell' and safe_declaration.mode==nil
    and next(shell_declaration.handlers)==nil and safe_declaration.handlers.start)
  assert(not compiler.run(shell_declaration,'start',{}, {},admission.context(admission.new(),'declaration-mode-run',0)))
  local variant=assert(compiler.compile(declaration..'-- exact second source',admission.context(admission.new(),'exact-source',0)))
  assert(variant.source~=safe_declaration.source and variant.handlers.start)
  -- Native source retains its bytes and can exceed the retired table width.
  local wide='function start() local t={'..string.rep('1,',4200)..'}; assert(#t==4200) end'
  local complete=assert(compiler.compile(wide,context(limits.compile_work)))
  assert(complete.generated==wide and complete.nodes>4096)
  assert(compiler.run(complete,'start',{}, {},admission.context(admission.new(),'native-wide',0)))
  local grouped='function start() local a,b,c=false,nil,3; a,b,c=b,c,a; computer.log("first"); computer.log("second") end'
  local retained={source=grouped,api_version=1,compiler_version=limits.compiler_version}
  local function execute(ctx)
    local prefix,effects={},{}
    local bind=admission.bind
    admission.bind=function(c)
      local work=bind(c)
      local function observed_reserve(fn,kind)
        return function(n)
          local ok=fn(n)
          if c==ctx and ok then prefix[#prefix+1]=kind..':'..n end
          return ok
        end
      end
      return observed_reserve(work,'w')
    end
    local called,ok,problem=pcall(compiler.run,retained,'start',{},
      {computer={log=function(text) effects[#effects+1]=text end}},ctx)
    admission.bind=bind; assert(called,ok)
    return ok,problem,table.concat(prefix,','),table.concat(effects,',')
  end
  local measured=admission.context(admission.new(),'grouped',0)
  assert(execute(measured))
  for _,kind in ipairs({'compile','shared'}) do
    local cost=kind=='shared' and measured.ledger.total or measured.machine[kind]
    for _,room in ipairs({0,cost-1,cost}) do
      local function budget()
        local c=admission.context(admission.new(),'grouped',0)
        if kind=='shared' then c.ledger.total=admission.host_ceiling(c.ledger,0)-room
        else c.machine.compile=limits.compile_work-room; c.ledger.total=c.machine.compile end
        return c
      end
      assert(compiler.compile(grouped,admission.context(admission.new(),'warm',0)))
      local warm=budget(); local a,ae,ap,aw=execute(warm)
      evict(); local cold=budget(); local b,be,bp,bw=execute(cold)
      assert(a==b and (not ae or ae.code==be.code and ae.line==be.line and ae.column==be.column))
      assert(ap==bp and aw==bw,'combined runtime reservations changed warm/cold paid prefix or effects')
      assert(warm.machine.work==cold.machine.work
        and warm.machine.compile==cold.machine.compile and warm.ledger.total==cold.ledger.total)
      assert(a==(room==cost),'grouped exact-fit boundary changed')
      count=count+1
    end
  end
  log('TC_COMPILER_CACHE_OK comparisons='..count..' exact-credits caller-isolation bounded-eviction mode-separated-shell-fallback native-source-boundary host-work-prefix')
end
return M
