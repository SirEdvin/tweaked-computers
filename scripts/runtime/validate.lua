local errors=require('scripts.runtime.errors')
local M={}
function M.arity(n,want)
  if n~=want then errors.raise('E_ARGUMENT','unexpected argument count; use dot calls') end
end
function M.plain_table(t,message)
  if type(t)~='table' or getmetatable(t)~=nil then errors.raise('E_ARGUMENT',message or 'plain table required') end
end
function M.fields(t,allowed,plain,unknown)
  M.plain_table(t,plain)
  local n=0
  for k in pairs(t) do
    if not allowed[k] then errors.raise('E_ARGUMENT',unknown or 'unknown field') end
    n=n+1
  end
  return n
end
function M.dense_array(t,check,context,plain,sparse)
  M.plain_table(t,plain or 'dense array required')
  local n=0
  for k in pairs(t) do n=n+1; check(k,n,context) end
  for i=1,n do if t[i]==nil then errors.raise('E_ARGUMENT',sparse or 'dense array required') end end
  return n
end
return M
