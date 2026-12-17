-- A bounded value graph, not executable state. References are private records;
-- guest lookalikes remain ordinary tables. Stable scalar-key order is canonical.
local limits=require('scripts.runtime.limits')
local errors=require('scripts.runtime.errors')
local M={}
local function fail(message,code) errors.raise(code or 'E_ARGUMENT',message) end
local function scalar(v)
  local t=type(v)
  return t=='boolean' or t=='number' and errors.finite(v) or t=='string'
end
local rank={boolean=1,number=2,string=3}
local function sorted(t,guard,charge)
  local keys={}
  for k in pairs(t) do
    guard.spend(1)
    if not scalar(k) then fail('shell table keys must be finite scalars','E_UNSUPPORTED') end
    charge(k); keys[#keys+1]=k
  end
  table.sort(keys,function(a,b)
    guard.spend(1+(type(a)=='string' and #a or 0)+(type(b)=='string' and #b or 0))
    if type(a)~=type(b) then return rank[type(a)]<rank[type(b)] end
    if type(a)=='boolean' then return a==false and b==true end
    return a<b
  end)
  return keys
end
local function meter(guard)
  local bytes=16
  return function(v)
    local n=type(v)=='string' and #v+16 or 16
    bytes=bytes+n
    if bytes>limits.shell_value_bytes then fail('retained shell graph capacity exceeded','E_LIMIT') end
    guard.spend(n+1)
  end
end
function M.encode(root,guard)
  local charge=meter(guard)
  local nodes,values,ids,depths={},{},{},{}
  local function value(v,depth)
    charge(v)
    if scalar(v) then return v end
    if type(v)~='table' and type(v)~='function' then fail('unsupported retained shell value','E_UNSUPPORTED') end
    if not ids[v] then
      if depth>limits.data_depth then fail('shell graph depth exceeded','E_LIMIT') end
      local descriptor=guard.binding(v)
      if not descriptor and not guard.is_plain(v) then fail('cannot retain functions, library namespaces or foreign objects','E_UNSUPPORTED') end
      local id=#values+1; ids[v]=id; values[id]=v; depths[id]=depth; nodes[id]=false
    end
    return {ref=ids[v]}
  end
  local first=value(root,0)
  local cursor=1
  while cursor<=#values do
    charge(cursor)
    local v=values[cursor]; local descriptor=guard.binding(v)
    if descriptor then
      local d={}
      for _,k in ipairs({'name','wire','generation','kind','method'}) do
        if descriptor[k]~=nil then charge(descriptor[k]); d[k]=descriptor[k] end
      end
      if descriptor.facade then d.facade=value(descriptor.facade,depths[cursor]+1) end
      nodes[cursor]={kind='binding',binding=d}
    else
      local keys=sorted(v,guard,charge)
      local entries={}
      for _,k in ipairs(keys) do entries[#entries+1]={key=k,value=value(v[k],depths[cursor]+1)} end
      nodes[cursor]={kind='table',entries=entries}
    end
    cursor=cursor+1
  end
  return {version=1,root=first.ref,nodes=nodes}
end
local function fields(t,allowed,guard)
  if type(t)~='table' or getmetatable(t) then fail('malformed shell graph record') end
  for k in pairs(t) do guard.spend(1); if not allowed[k] then fail('unknown shell graph field') end end
end
local function array(t,guard)
  if type(t)~='table' or getmetatable(t) then fail('malformed shell graph vector') end
  local n=0
  for k in pairs(t) do
    guard.spend(1); n=n+1
    if not errors.integer(k,1,9007199254740991) then fail('shell graph vector limit','E_LIMIT') end
  end
  for i=1,n do if t[i]==nil then fail('sparse shell graph vector') end end
  return n
end
function M.decode(graph,guard)
  if graph==nil then guard.spend(1); return {} end
  fields(graph,{version=true,root=true,nodes=true},guard)
  if graph.version~=1 or graph.root~=1 then fail('unsupported retained shell graph','E_UNSUPPORTED') end
  local charge=meter(guard)
  charge(graph.root)
  local n=array(graph.nodes,guard)
  if n==0 then fail('missing shell root') end
  local values={}
  for i=1,n do
    local node=graph.nodes[i]
    fields(node,{kind=true,entries=true,binding=true},guard); charge(i)
    if node.kind=='table' and node.binding==nil then
      local count=array(node.entries,guard)
      guard.spend(count+1); values[i]={}
    elseif node.kind=='binding' and node.entries==nil and i~=1 then
      fields(node.binding,{name=true,wire=true,generation=true,kind=true,method=true,facade=true},guard)
      for k,v in pairs(node.binding) do if k~='facade' then if not scalar(v) then fail('malformed binding scalar') end; charge(v) end end
      if not node.binding.method then
        if node.binding.facade then fail('facade cannot have a parent facade') end
        values[i]=guard.restore_binding(node.binding)
      end
    else fail('invalid shell graph node') end
  end
  local function value(v)
    charge(v)
    if scalar(v) then return v end
    fields(v,{ref=true},guard)
    if not errors.integer(v.ref,1,n) then fail('dangling shell graph reference') end
    return values[v.ref]
  end
  for i=1,n do
    local node=graph.nodes[i]
    if node.kind=='binding' and node.binding.method then
      local parent=node.binding.facade
      if parent then
        fields(parent,{ref=true},guard)
        if not errors.integer(parent.ref,1,n) or graph.nodes[parent.ref].kind~='binding' or graph.nodes[parent.ref].binding.method then fail('invalid captured facade reference') end
        charge(parent)
      end
      values[i]=guard.restore_binding(node.binding,parent and values[parent.ref])
    end
  end
  for i=1,n do
    local node=graph.nodes[i]
    if node.kind=='table' then
      local seen={}
      for _,entry in ipairs(node.entries) do
        fields(entry,{key=true,value=true},guard)
        local k=entry.key
        if not scalar(k) or seen[k] then fail('invalid or duplicate shell graph key') end
        seen[k]=true; charge(k)
        if i==1 and (type(k)~='string' or not k:match('^[a-zA-Z_][a-zA-Z_0-9]*$')) then fail('invalid shell global name') end
        if i==1 and guard.reserved_global(k) then
          fail('reserved shell global: '..k..'; data retained. Confirm Reset Shell to discard scratch values','E_UNSUPPORTED')
        end
        values[i][k]=value(entry.value)
      end
    end
  end
  -- The encoder assigns IDs in first-discovery order, including captured facades.
  local depths,discovered={[1]=0},1
  local function discover(v,parent)
    if type(v)~='table' or depths[v.ref] then return end
    if v.ref~=discovered+1 then fail('invalid shell reference order') end
    local depth=depths[parent]+1
    if depth>limits.data_depth then fail('shell graph depth exceeded','E_LIMIT') end
    depths[v.ref]=depth; discovered=v.ref
  end
  for i,node in ipairs(graph.nodes) do
    if not depths[i] then fail('unreachable shell graph node') end
    if node.entries then
      for _,entry in ipairs(node.entries) do discover(entry.value,i) end
    elseif node.binding.facade then discover(node.binding.facade,i) end
  end
  return values[1]
end
return M
