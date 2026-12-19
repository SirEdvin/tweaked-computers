local budgets = require('scripts.runtime.budget-settings')
-- Rebuild only ephemeral effective limits at control parsing, including reload.
-- Never renew retained tick credits or execute player source here.
budgets.refresh()
script.on_event(defines.events.on_runtime_mod_setting_changed,budgets.refresh)
local registry = require('scripts.registry')
-- All trusted imports and hook registration occur at control parsing time.
local scheduler = require('scripts.scheduler')
if script.active_mods['tc-smoke'] and settings.startup['tc-smoke-production-fixture']
  and settings.startup['tc-smoke-production-fixture'].value=='tests.monitor_demand_engine' then
  require('tests.monitor_demand_observer')
end
local defs = require('scripts.device-definitions')
local lifecycle = require('scripts.lifecycle')
local peripheral = require('scripts.services.peripheral')
local editor = require('scripts.ui.editor')
local interaction = require('scripts.ui.interaction')
local dashboard_ui = require('scripts.ui.dashboard')
local dashboard_charts = require('scripts.ui.dashboard-charts')
local inspector = require('scripts.ui.peripheral-inspector')
local logic = require('scripts.services.logic')
local kv = require('scripts.services.kv')
local monitor = require('scripts.services.monitor')
local recipe_searcher = require('scripts.services.recipe-searcher')
local factoriopedia_interface = require('scripts.services.factoriopedia-interface')
local production_statistics = require('scripts.services.production-statistics')
require('scripts.services.drone-station')
local flight=require('scripts.drone-flight')
local dashboard = require('scripts.services.dashboard')
local modem = require('scripts.services.modem')
local speaker = require('scripts.services.speaker')
local snapshots = require('scripts.lifecycle-data')
local blueprints = require('scripts.blueprints')
local computer_undo = require('scripts.computer-undo')
local monitor_rendering = require('scripts.rendering')
local device_art = require('scripts.device-art')
editor.register_inspector(require('scripts.ui.network-inspector'))

local built_filters,removed_filters,cloned_filters={},{},{}
for _,def in pairs(defs.devices) do
  local entry={filter='name',name=def.entity_name}
  built_filters[#built_filters+1]=entry
  removed_filters[#removed_filters+1]=entry
  cloned_filters[#cloned_filters+1]=entry
end
for name in pairs(defs.drone_helpers) do
  local entry={filter='name',name=name}
  built_filters[#built_filters+1]=entry
  cloned_filters[#cloned_filters+1]=entry
end
for pad in pairs(defs.pad_roles) do
  local entry={filter='name',name=pad}
  built_filters[#built_filters+1]=entry
  built_filters[#built_filters+1]={filter='ghost_name',name=pad}
  cloned_filters[#cloned_filters+1]=entry
end
removed_filters[#removed_filters+1]={filter='name',name='tc-drone'}
cloned_filters[#cloned_filters+1]={filter='name',name='tc-drone'}
local computer_ghost={filter='ghost_name',name=defs.devices.computer.entity_name}
built_filters[#built_filters+1]=computer_ghost
removed_filters[#removed_filters+1]=computer_ghost
removed_filters[#removed_filters+1]={filter='name',name='radar'}
removed_filters[#removed_filters+1]={filter='name',name='programmable-speaker'}
if script.active_mods['space-age'] then
  removed_filters[#removed_filters+1]={filter='name',name='tc-interplanetary-radar'}
end
local deconstruct_filters={
  {filter='name',name=defs.devices.computer.entity_name},
  {filter='name',name=defs.devices.monitor.entity_name},
}
local function register_filtered(events,handler,filters)
  for _,id in ipairs(events) do script.on_event(id,handler,filters) end
end
local function initialize_all(event)
  if event then registry.reconfigure(event) else registry.initialize() end
  lifecycle.unlocks(); kv.initialize_existing(); snapshots.initialize_existing()
end

register_filtered({defines.events.on_built_entity,defines.events.on_robot_built_entity,
  defines.events.on_space_platform_built_entity},lifecycle.on_built,built_filters)
script.on_event({defines.events.script_raised_built,defines.events.script_raised_revive},lifecycle.on_built)
register_filtered({defines.events.on_player_mined_entity,defines.events.on_robot_mined_entity,
  defines.events.on_space_platform_mined_entity,defines.events.on_entity_died},lifecycle.on_removed,removed_filters)
script.on_event(defines.events.script_raised_destroy,lifecycle.on_removed)
script.on_event(defines.events.on_entity_cloned,lifecycle.on_cloned,cloned_filters)
script.on_event(defines.events.on_marked_for_deconstruction,function(event)
  computer_undo.on_marked(event); monitor_rendering.marked(event)
end,deconstruct_filters)
script.on_event(defines.events.on_cancelled_deconstruction,function(event)
  computer_undo.on_cancelled(event); monitor_rendering.marked(event)
end,deconstruct_filters)
script.on_event({defines.events.on_undo_applied,defines.events.on_redo_applied},computer_undo.on_applied)
script.on_event(defines.events.on_gui_opened,interaction.on_opened)
script.on_event(defines.events.on_gui_closed,function(event) editor.on_closed(event); inspector.on_closed(event); dashboard_ui.on_closed(event) end)
script.on_event(defines.events.on_gui_click,function(event)
  editor.on_click(event); inspector.on_click(event); dashboard_ui.on_click(event); interaction.on_click(event)
end)
script.on_event(defines.events.on_gui_text_changed,editor.on_text)
script.on_event(defines.events.on_gui_confirmed,editor.on_confirmed)
script.on_event(defines.events.on_gui_selected_tab_changed,function(event) editor.on_tab(event); dashboard_ui.on_tab(event) end)
script.on_event(defines.events.on_gui_selection_state_changed,editor.on_selection)
script.on_event(defines.events.on_gui_checked_state_changed,editor.on_checked)
script.on_event('tc-interact',interaction.on_input)
script.on_event({'tc-rotate','tc-reverse-rotate'},interaction.on_rotate)
script.on_event({defines.events.on_player_left_game,defines.events.on_player_died,
  defines.events.on_player_changed_force,defines.events.on_player_changed_surface},function(event)
    editor.on_player_unavailable(event); inspector.on_player_unavailable(event); dashboard_ui.on_player_unavailable(event)
  end)
script.on_event({defines.events.on_player_display_resolution_changed,
  defines.events.on_player_display_scale_changed},function(event) editor.on_size(event); inspector.on_size(event); dashboard_ui.on_size(event) end)
script.on_event(defines.events.on_force_created,function(event) dashboard_charts.hide_from_force(event.force) end)
script.on_init(function() initialize_all() end)
script.on_load(registry.retained)
script.on_configuration_changed(initialize_all)
script.on_event(defines.events.on_player_setup_blueprint,blueprints.on_setup)
script.on_event(defines.events.on_entity_settings_pasted,blueprints.on_pasted)
script.on_event({defines.events.on_pre_surface_deleted,defines.events.on_pre_surface_cleared},lifecycle.on_surface_removed)
script.on_event(defines.events.on_forces_merging,lifecycle.on_forces_merging)
script.on_event(defines.events.on_object_destroyed,function(event) lifecycle.on_object_destroyed(event); computer_undo.on_destroyed(event) end)
local configurator = require('scripts.services.configurator')
script.on_event(defines.events.on_player_rotated_entity,lifecycle.on_rotated)
script.on_event(defines.events.on_ai_command_completed,flight.on_arrival)
script.on_event(defines.events.on_chunk_generated,flight.on_generated)
script.on_event(defines.events.on_tick,function(event) scheduler.tick(event.tick) end)

-- Opt-in dev/test harness: one mod owns native entity events.
if script.active_mods['tc-smoke'] and settings.startup['tc-smoke-production-fixture'] then
  local allowed={}
  for _,module in ipairs({
    'tests.acceptance_client_engine','tests.acceptance_monitor_engine',
    'tests.dashboard_client_engine','tests.dashboard_dependency_engine',
    'tests.dashboard_engine','tests.dashboard_lifecycle_engine',
    'tests.drone_engine','tests.drone_flight_engine','tests.drone_work_engine','tests.drone_field_engine',
    'tests.drone_recovery_engine','tests.drone_client_engine','tests.drone_resume_engine',
    'tests.editor_reference_client_engine','tests.factoriopedia_client_engine',
    'tests.factoriopedia_engine','tests.factoriopedia_large_engine',
    'tests.integration_engine','tests.lifecycle_engine','tests.logic_recipe_engine',
    'tests.modem_competition_engine','tests.modem_engine','tests.monitor_animation_engine',
    'tests.monitor_budget_engine','tests.monitor_demand_engine','tests.monitor_feedback_engine',
    'tests.monitor_plot_baseline_engine','tests.monitor_presentation_engine',
    'tests.monitor_state_idle','tests.monitor_state_pending','tests.monitor_state_preparing',
    'tests.monitor_state_ready','tests.monitor_state_retiring','tests.monitor_state_waiting',
    'tests.native_circuit_engine','tests.peripheral_inspector_client_engine',
    'tests.peripheral_inspector_engine','tests.production_statistics_client_engine',
    'tests.production_statistics_engine','tests.production_statistics_large_engine',
    'tests.production_statistics_timing_engine','tests.radar_client_engine','tests.radar_engine',
    'tests.recipe_searcher_client_engine','tests.recipe_searcher_engine','tests.redesign_engine',
    'tests.recovery_engine','tests.reference_tutorials_engine','tests.runtime_budget_engine','tests.scheduling_engine',
    'tests.scheduling_idle_engine','tests.shell_client_engine','tests.shell_cold',
    'tests.speaker_client_engine','tests.speaker_competition_engine','tests.speaker_engine',
    'tests.ui_live_client_engine',
  }) do allowed[module]=true end
  local name=settings.startup['tc-smoke-production-fixture'].value
  assert(allowed[name],'unknown production-context fixture')
  local test=require(name) -- control parsing only; never a guest source loader
  script.on_init(function() initialize_all(); test.run(); log('TC_SMOKE_OK') end)
  script.on_load(function() registry.retained(); if test.on_load then test.on_load() end end)
  script.on_event(defines.events.on_tick,test.on_tick)
  script.on_configuration_changed(function(event) initialize_all(event); test.on_configuration_changed() end)
  if test.on_player_joined then
    script.on_event({defines.events.on_player_created,defines.events.on_player_joined_game},test.on_player_joined)
  end
end
