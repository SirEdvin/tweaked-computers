-- Defaults, not a release latency promise. Runtime-global settings replace the
-- compile and shared host ceilings without resetting ledgers.
return {
  api_version = 1, compiler_version = 4, storage_version = 2,
  source_bytes = 16384,
  source_nesting = 48,
  identifier_bytes = 64,
  compile_work = 1250000, host_work_per_tick = 5000000,
  aggregate_subscriptions = 1024,
  state_bytes = 65536, data_depth = 16,
  event_queue_entries = 128, event_queue_bytes = 65536, timers = 64, subscriptions = 64,
  network_nodes = 256, network_edges = 512, topology_latency_ticks = 60,
  sync_group_refs = 8, sync_group_members = 4, sync_group_cells = 10584, sync_groups_per_run = 1,
  peripheral_call_bytes = 65536,
  console_bytes = 16384, fail_safe_latency_ticks = 1,
  shell_source_bytes = 4096, shell_value_bytes = 16384,
  shell_pending_bytes = 16384, shell_sessions = 64,
  registry_entries = 4096, owned_children = 8,
  maintenance_work_per_tick = 200000, host_hooks = 16
}
