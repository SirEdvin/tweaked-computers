-- Bounded host-only status presentation. Native prototypes own body/shadow art.
local registry=require('scripts.registry')
local scheduler=require('scripts.scheduler')
local lifecycle=require('scripts.lifecycle')
local defs=require('scripts.device-definitions')
local warehouse=require('scripts.drone-warehouse')
local M={}
local directions={[0]='north',[4]='east',[8]='south',[12]='west'}
local function clear(rec)
  if rec.status_art and rec.status_art.object.valid then rec.status_art.object.destroy() end
  rec.status_art=nil
end
local function refresh(rec,tick,spend)
  if rec.native_carrier or rec.physical_version~=1 or not rec.body.valid then return end
  if rec.kind=='drone_dock' then return end
  if rec.kind=='drone_station' then
    local state=warehouse.light(rec)
    local old=rec.status_art
    if old and old.object.valid and old.name==state and old.direction==rec.direction then return end
    spend(32)
    -- The lamp on the windsock mast rotates with the deck, not the camera.
    local x,y=defs.transform(-.878,-.402,rec.direction)
    local object=rendering.draw_circle{surface=rec.body.surface,radius=.085,filled=true,
      target={type='entity',entity=rec.body,offset={x,y-2.428/math.sqrt(2)}},
      color=state=='fault' and {1,.1,.05} or state=='empty' and {1,.57,.03} or {.15,1,.4}}
    clear(rec); rec.status_art={name=state,direction=rec.direction,object=object}
    return
  end
  local state='powered'
  if rec.physical_error or rec.status=='faulted' or rec.mining_guard=='unsupported-database' then state='fault'
  elseif not lifecycle.available(rec) then state='fault'
  elseif rec.kind=='computer' then state=rec.status=='running' and 'blinking' or 'off' end
  local direction=directions[rec.kind=='monitor' and rec.direction or rec.body.direction]
  if direction then
    -- The engine animates the running light at 0.1 frame/tick: frame floor(tick/10)%4.
    local blinking=state=='blinking'
    local name='tc-status-'..rec.kind..'-'..direction..'-'..state..(blinking and '' or '-0')
    local old=rec.status_art
    if not old or not old.object.valid or old.name~=name then
      spend(32)
      -- Allocate before retiring the previous object; no empty stale handle.
      local object
      if blinking then
        object=rendering.draw_animation{animation=name,surface=rec.body.surface,target=rec.body,
          render_layer='higher-object-above',animation_speed=0.1,animation_offset=0}
      else
        object=rendering.draw_sprite{sprite=name,surface=rec.body.surface,
          target=rec.body,render_layer='higher-object-above'}
      end
      clear(rec); rec.status_art={name=name,object=object}
    end
    rec.monitor_art_dirty=nil
  end
end
local function refresh_due(item,tick,spend)
  local rec=registry.record(item.id)
  if rec==item.owner and rec.generation==item.generation then
    local deadline=refresh(rec,tick,spend)
    if deadline then registry.maintenance_set('art',rec.id,rec,deadline) end
  end
end
function M.tick(tick,spend)
  scheduler.drain_clock('art',tick,spend,128,refresh_due)
end
registry.register_initializer('device-status-art',function(root)
  if not registry.supported(root) or not registry.scheduling_supported(root) then return end
  local valid,clock=pcall(registry.maintenance_clock,'art')
  if not valid then root.scheduling_diagnostic=clock; return end
  if clock.initialized~=nil then return end
  clock.initialized=1
  for _,id in ipairs(root.order) do registry.art_changed(registry.record(id)) end
end)
registry.register_cleanup('device-status-art',function(rec) clear(rec) end)
scheduler.register_phase('render','device-status-art',M.tick,
  function(root,tick) return registry.clock_due(root,'art',tick) end)
return M
