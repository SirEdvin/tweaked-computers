# Spec Delta

## MODIFIED Requirements

### Requirement: Reproducible publication and distributable definitions
Documentation generation SHALL be reproducible with pinned build-time tools. Freshness verification SHALL detect stale derived outputs without modifying sources. The default release mod package SHALL contain its matching inert public definitions (`api/*.d.lua`) and generated Reference data (`scripts/ui/api-reference.lua`) without bundling repository documentation trees, OpenSpec contracts, or test suites, and without requiring documentation tools or online access at runtime. Test archives built with explicit test inclusion MAY include those verification inputs.

#### Scenario: Repeat a clean documentation build
- **WHEN** the same inputs are generated twice in clean output locations
- **THEN** equivalent outputs are byte-identical and all internal links and type references resolve
- **AND** missing or manually altered generated content fails the read-only freshness check.

#### Scenario: Inspect the released package
- **WHEN** a candidate release package is built with default settings
- **THEN** its inert `api/*.d.lua` definitions and generated `scripts/ui/api-reference.lua` bytes correspond to the tested source revision
- **AND** `tests/`, `docs/`, `openspec/`, language-server binaries, build caches, host credentials, and game distributions are excluded.
