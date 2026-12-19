data:extend{{type='bool-setting',name='tc-recovery-mode',setting_type='startup',default_value=false,order='tc-recovery'}}
data:extend{{type='int-setting',name='tc-drones-per-station',setting_type='startup',
  default_value=10,minimum_value=1,maximum_value=256,order='tc-drones'}}
local budgets=require('scripts.runtime.budget-settings')
for index,definition in ipairs(budgets.definitions) do
  data:extend{{type='int-setting',name=definition.name,setting_type='runtime-global',
    default_value=definition.default_value,minimum_value=definition.minimum_value,
    maximum_value=definition.maximum_value,order='tc-budget-'..index}}
end
