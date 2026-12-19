-- Keep the native chest window. The inspector clock only samples open panels.
local registry=require('scripts.registry')
local model=require('scripts.ui.peripheral-inspector-model')
local lifecycle=require('scripts.lifecycle')
local bays=require('scripts.drone-bays')
local M={}
local function tr(key,...) return {'tc-warehouse.'..key,...} end
local function grade(key) return {'?',prototypes.quality[key].localised_name,key} end
function M.select(player)
  local id=bays.selected(player,player.selected)
  if not id then return end
  local fleet=registry.get().fleet
  fleet.selected=fleet.selected or {}
  fleet.selected[player.index]=id
  player.print(tr('selected',id))
  return true
end
function M.close(player,s)
  local frame=player.gui.relative.tc_warehouse
  if frame and frame.tags.token==s.token then frame.destroy() end
  model.close(player.index,s.token)
end
local function current(player,s)
  local f=player.gui.relative.tc_warehouse
  if not f or f.tags.token~=s.token or not f.visible or not f.enabled then return end
  local ok,r=pcall(model.current,player,s.token)
  if ok and player.opened==r.body then return f,r end
end
function M.refresh(player,s,tick,spend)
  local f,r=current(player,s)
  if not f then M.close(player,s); return end
  f.sample.caption=tr('stale')
  spend(512+64*bays.used(r))
  if not lifecycle.available(r) then f.sample.caption=tr('unavailable'); return true end
  local tank=r.children.tank
  local fluid=tank.get_fluid(1)
  f.tank.caption=tr('tank',fluid and prototypes.fluid[fluid.name].localised_name or tr('empty'),
    fluid and string.format('%.2f',fluid.amount) or '0',tank.get_fluid_capacity(1))
  if r.kind=='drone_station' then
    f.power.caption=tr('power',math.floor(r.children.buffer.energy))
    f.usage.caption=tr('usage',bays.used(r),bays.capacity())
    local ids,labels,signature={},{},{}
    local selected=s.ids and s.ids[f.members.selected_index]
    local index=0
    for i,id in ipairs(r.bays or {}) do
      local d=registry.get().fleet.drones[id]
      local state=d.entity and 'flying' or 'docked'
      local order=d.ticket and r.orders[d.ticket]
      if order then state=order.state end
      ids[i]=id; labels[i]=tr('member',id,grade(d.quality),tr(state),d.ticket or '')
      signature[i]=id..state..(d.ticket or '')
      if id==selected then index=i end
    end
    if r.reserved and r.reserved>0 then
      for _,result in ipairs(r.results) do
        if not registry.get().fleet.drones[result.drone] then
          labels[#labels+1]=tr('lost',result.drone,result.ticket)
          ids[#ids+1]=result.drone; signature[#signature+1]=result.ticket
          if result.drone==selected then index=#ids end
        end
      end
    end
    local key=table.concat(signature,',')
    if key~=s.key then
      f.members.items=#ids>0 and labels or {tr('none')}
      if index==0 then index=1 end
      f.members.selected_index=index
      f.members.enabled=#ids>0
      s.ids=ids; s.key=key
    end
    local drone=registry.get().fleet.drones[ids[f.members.selected_index]]
    f.tc_retrieve.enabled=drone~=nil and not drone.ticket and not drone.entity and not drone.fluid and drone.cargo.is_empty()
  end
  f.sample.caption=tr('sample',tick)
  return true
end
function M.open(player,rec)
  local root=player.gui.relative
  if root.tc_warehouse then root.tc_warehouse.destroy() end
  local ok,s=pcall(model.open,player,rec.id)
  if not ok then return end
  s.warehouse=true
  local f=root.add{type='frame',name='tc_warehouse',direction='vertical',caption=rec.body.localised_name,
    tags={token=s.token},anchor={gui=defines.relative_gui_type.container_gui,
      position=defines.relative_gui_position.right,name=rec.body.name}}
  f.add{type='label',name='tank'}
  if rec.kind=='drone_station' then
    local name=f.add{type='text-box',name='identity',text=rec.id}
    name.read_only=true; name.style.height=32
    f.add{type='label',name='power'}
    f.add{type='label',name='usage'}
    f.add{type='drop-down',name='members',items={},enabled=false}.style.width=295
    f.add{type='button',name='tc_retrieve',caption=tr('retrieve'),enabled=false}
    local labels={}; s.qualities={}
    for key,q in pairs(prototypes.quality) do
      if key=='normal' or not q.hidden then
        s.qualities[#labels+1]=key; labels[#labels+1]=grade(key)
      end
    end
    f.add{type='drop-down',name='grade',items=labels,selected_index=1,visible=#labels>1}
    f.add{type='button',name='tc_register',caption=tr('register'),tooltip=tr('source')}
    local fleet=registry.get().fleet
    s.adopt=fleet.selected and fleet.selected[player.index]
    if s.adopt then f.add{type='button',name='tc_adopt',caption=tr('adopt',s.adopt)} end
  end
  f.add{type='label',name='sample',caption=tr('pending')}
  f.add{type='line'}
  f.add{type='button',name='tc_remove',caption=tr('remove')}
end
function M.on_click(event)
  local button=event.element
  if not button or not button.valid or not button.enabled or not button.visible then return end
  local s=model.session(event.player_index)
  if not s or not s.warehouse then return end
  local player=game.get_player(event.player_index)
  if not player or not player.valid then return end
  local f,rec=current(player,s)
  if not f or button.parent~=f then return end
  local group=player.permission_group
  local reason
  if button==f.tc_remove then
    if group and not group.allows_action(defines.input_action.begin_mining) then reason='access'
    else reason=lifecycle.pickup_warehouse(rec,player) end
  elseif rec.kind~='drone_station' then return
  elseif group and not group.allows_action(defines.input_action.gui_inventory_action) then reason='access'
  elseif button==f.tc_register then reason=bays.register(rec,player,s.qualities[f.grade.selected_index])
  elseif button==f.tc_retrieve then reason=bays.retrieve(rec,player,s.ids and s.ids[f.members.selected_index])
  elseif button==f.tc_adopt and s.adopt then
    reason=bays.adopt(rec,player,s.adopt)
    if not reason or reason=='changed' then
      registry.get().fleet.selected[player.index]=nil; s.adopt=nil; button.destroy()
    end
  else return end
  if reason then player.print(tr(reason)) end
end
return M
