# Spec Delta

## MODIFIED Requirements

### Requirement: Blueprint and item continuity across shell changes
Blueprint, ghost and clone paths SHALL remain supported for the current canonical prototypes without hidden helper items or duplicate drops. New placed computers SHALL remain stopped and blueprint copies MUST NOT acquire application state or KV contents. Non-computer data-bearing items SHALL retain their approved restoration behavior; legacy computer-item payloads SHALL follow the explicit discard policy.

#### Scenario: Use an older blueprint after upgrade
- **WHEN** a player builds a valid blueprint of current canonical devices
- **THEN** the intended devices, captured saved source/settings and role-specific wires are restored without requiring hidden helper items or duplicating application data
- **AND** retired pre-0.1.24 legacy-shell and legacy-port prototypes are no longer shipped for automatic conversion.

#### Scenario: Replace a mined data-bearing device
- **WHEN** a mined computer or database item is placed afterward
- **THEN** an ordinarily placed computer starts blank and stopped with a new identity despite any old item payload
- **AND** the database's approved contents and deadlines are restored under its existing item contract.

### Requirement: Reliable monitor invalidation delivery
Accepted physical, settings and ownership transitions SHALL notify the affected monitor work before stale state can be published. Repeated notifications SHALL remain bounded by retained devices and work rather than event history. Budget refusal, further invalidation and save/reload SHALL NOT lose the need for reconciliation, visibility changes or cleanup.

#### Scenario: Supported lifecycle entry points
- **WHEN** placement, revival, clone, rotation, actual removal, settings paste, force merge or surface removal affects a monitor
- **THEN** the existing lifecycle handlers deliver the corresponding monitor invalidation without requiring a guest call or a periodic full signature sweep
- **AND** clone/item isolation, settings inheritance, helper ownership and removal guarantees remain unchanged.

#### Scenario: Deferred work followed by another change
- **WHEN** a monitor transition has scheduled reconciliation or cleanup but admission defers it and another relevant transition occurs
- **THEN** the newer invalidation remains represented until valid current state commits or owned cleanup completes
- **AND** repeated scheduling neither renews credits nor retains one work record per repeated event.

#### Scenario: Initialization and unsupported retained state
- **WHEN** retained monitor observation metadata has an unsupported or pre-0.1.24 representation
- **THEN** it remains recoverable and fails closed rather than authorizing unsafe operation or running a legacy alpha migration
- **AND** ordinary load performs no world mutation, queue reconstruction, guest execution or native object creation.

### Requirement: Packaged engine and graphical acceptance
Release acceptance SHALL exercise the exact built archive in base-only and expansion configurations, cold save/load, actual client rendering/input and multiplayer determinism. Default release packages SHALL omit test suites, repository documentation trees, and OpenSpec contracts while retaining runtime files and matching inert public API definitions; test archives built with explicit test inclusion SHALL carry the verification fixtures required by packaged engine harnesses. Headless or mocked checks MUST NOT be represented as graphical or multiplayer acceptance.

#### Scenario: A headless-only validation run
- **WHEN** headless tests pass without a graphical client
- **THEN** the verification record still lists sprite alignment, touch/editor interaction and multiplayer-client behavior as outstanding.

#### Scenario: Release versus test archive inventory
- **WHEN** the package builder runs with default release settings versus explicit test-archive inclusion
- **THEN** the release archive omits `tests/`, `docs/`, and `openspec/` while shipping runtime scripts, prototypes, assets, locale, vendor parser, `api/*.d.lua`, and generated `scripts/ui/api-reference.lua`
- **AND** the test-archive mode includes the packaged test modules and verification contracts needed by headless engine harnesses.

## REMOVED Requirements

### Requirement: Existing-alpha interaction migration
**Reason**: Pre-0.1.24 alpha save and legacy-carrier conversion shims are retired to eliminate inline compatibility branches and inert legacy prototypes from runtime hot paths.
**Migration**: Start a fresh save or update from a canonical 0.1.24 save. Unsupported pre-0.1.24 alpha save data remains inert rather than being silently reset.

### Requirement: Upgrade without power-helper or scheduling data loss
**Reason**: Pre-0.1.24 alpha power-helper retirement and legacy scheduling-membership upgrade paths are retired along with inert legacy prototypes and upgrade drivers.
**Migration**: Start a fresh save or update from a canonical 0.1.24 save. Unsupported pre-0.1.24 retained records fail closed without silently overwriting recoverable data.
