local admission=require('scripts.runtime.admission')
local environment=require('scripts.runtime.environment')
local limits=require('scripts.runtime.limits')
local M={}
function M.run()
  local ledger=admission.new()
  assert(ledger.version==2)
  local ctx=admission.context(ledger,'host-only',7)
  assert(ctx.machine.allocations==nil and select('#',admission.bind(ctx))==1)
  local spend=admission.bind(ctx)
  assert(spend(500001),'retired callback ceiling still applies')
  local env=environment.new(ctx,{}); env.initialize()
  local before=ledger.total
  env.execute(assert(load('local t={}; for i=1,2048 do t[i]=i end; assert(#t==2048)','@computer','t',env.globals)))
  assert(ledger.total==before)
  local ceiling=limits.host_work_per_tick
  limits.host_work_per_tick=ledger.total+limits.maintenance_work_per_tick
  assert(not spend(1) and ledger.total==before,'live decrease renewed host credits')
  limits.host_work_per_tick=ceiling
  local trace={3,5,7,total=15}
  ledger.total=admission.host_ceiling(ledger,7)-9
  before=ledger.total
  assert(not admission.replay_work(ctx,trace) and ledger.total==before+8)
  assert(not pcall(admission.reserve,ctx,'allocations',1))
  admission.context(ledger,'next-tick',8)
  assert(not pcall(spend,1) and not pcall(admission.reserve,ctx,'work',1))
  local current=admission.context(ledger,'identity',8)
  local bound=admission.bind(current)
  ledger.machines.identity={work=0,compile=0}
  assert(not pcall(bound,1) and not pcall(admission.reserve,current,'work',1))
  log('TC_CONTRACT native-host-admission-live-ceilings-and-identity')
  local maintenance={maintenance_tick=17,maintenance_spent=123}
  local machine={work=50,compile=20}
  local current_ledger={version=2,tick=17,total=100,machines={canonical=machine},maintenance=maintenance}
  assert(admission.valid(current_ledger) and current_ledger.total==100)
  local remaining=admission.host_ceiling(current_ledger,17)-current_ledger.total
  assert(admission.reserve(admission.context(current_ledger,'canonical',17),'work',remaining))
  assert(not admission.reserve(admission.context(current_ledger,'neighbor',17),'work',1))
  for _,bad in ipairs({
    {version=1,tick=17,total=100,machines={legacy={work=50,compile=20,allocations=30}}},
    {version=99,tick=17,total=100,machines={}},
    {version=2,tick=17,total=100,machines={legacy={work=-1,compile=20}}},
    {version=2,tick=17,total=100,machines={legacy={work=50,compile=20,allocations=30}}},
    {version=2,tick=17,total=1,machines={legacy={work=50,compile=20}}}
  }) do
    local version,total,machines=bad.version,bad.total,bad.machines
    assert(not admission.valid(bad))
    assert(bad.version==version and bad.total==total and bad.machines==machines)
  end
  log('TC_CONTRACT native-ledger-validation-without-legacy-upgrade')
  local host,compile,maintenance_limit=limits.host_work_per_tick,limits.compile_work,limits.maintenance_work_per_tick
  limits.host_work_per_tick,limits.compile_work,limits.maintenance_work_per_tick=1000,400,0
  for _,kind in ipairs({'work','compile'}) do
    for _,replay in ipairs({false,true}) do
      local c=admission.context(admission.new(),'prepare',1)
      assert(admission.reserve(c,kind,250))
      if kind=='work' then assert(admission.reserve(c,'work',600)) end
      local spent=c.ledger.total
      admission.begin_preparation(c)
      local accepted
      if replay then accepted=(kind=='work' and admission.replay_work or admission.replay_compile)(c,{100,200,total=300})
      else assert(admission.reserve(c,kind,100)); accepted=admission.reserve(c,kind,200) end
      assert(not accepted and admission.finish_preparation(c) and c.preparation==nil)
      assert(c.ledger.total==spent+100,'preparation refusal refunded its accepted prefix')
    end
  end
  local c=admission.context(admission.new(),'bound-prepare',1)
  local bound_spend=admission.bind(c)
  assert(bound_spend(950)); admission.begin_preparation(c)
  assert(not bound_spend(100) and admission.finish_preparation(c))
  for _,kind in ipairs({'work','compile'}) do
    c=admission.context(admission.new(),'impossible',1)
    admission.begin_preparation(c)
    local amount=kind=='work' and 1001 or 401
    assert(not admission.reserve(c,kind,amount) and not admission.finish_preparation(c))
  end
  c=admission.context(admission.new(),'impossible-bound',1)
  admission.begin_preparation(c)
  assert(not admission.bind(c)(1001) and not admission.finish_preparation(c))
  limits.host_work_per_tick,limits.compile_work,limits.maintenance_work_per_tick=host,compile,maintenance_limit
  log('TC_CONTRACT preparation-prefix-admission-without-credit-refunds')
  for _,kind in ipairs({'work','compile'}) do
    for _,mode in ipairs({'direct','bound','replay'}) do
      local ctx=admission.context(admission.new(),'last',1)
      local bound=admission.bind(ctx)
      local limit=admission.host_ceiling(ctx.ledger,1)
      assert(admission.reserve(ctx,'work',limit-1))
      admission.begin_preparation(ctx)
      assert(admission.reserve(ctx,kind,1))
      admission.start(ctx)
      assert(not admission.reserve(admission.context(ctx.ledger,'other',1),'work',1))
      assert(admission.reserve(ctx,'compile',2))
      if mode=='direct' then assert(admission.reserve(ctx,'work',limit-2))
      elseif mode=='bound' then assert(bound(limit-2))
      else assert(not admission.replay_work(ctx,{limit-3,1,1,total=limit-1})) end
      assert(not bound(1) and not admission.reserve(ctx,'work',1) and not admission.replay_compile(ctx,{1,total=1}))
      assert(ctx.remaining==0 and ctx.ledger.total==limit*2 and admission.valid(ctx.ledger))
    end
  end
  log('TC_CONTRACT exact-individual-last-shared-unit-both-kinds-no-refund')
  local max=999800000
  local peak=admission.new(); peak.tick=8; peak.closed=max; peak.total=max*2
  peak.machines.a={work=peak.total,compile=0}
  assert(admission.valid(peak) and admission.context(peak,'a',8).machine.work==max*2)
  peak.total=peak.total+1; assert(not admission.valid(peak))
  peak.total=max*2; peak.closed=max-1; assert(not admission.valid(peak))
  peak.closed=nil; assert(not admission.valid(peak))
  log('TC_CONTRACT maximum-retained-shared-plus-started-work')
  log('TC_CONTRACT_TOTAL 5')
end
return M
