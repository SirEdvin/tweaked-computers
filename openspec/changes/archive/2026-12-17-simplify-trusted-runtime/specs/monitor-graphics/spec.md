# Spec Delta

## MODIFIED Requirements

### Requirement: Graphics object capacity
Graphics objects SHALL count, with all other monitor presentation objects, against the existing aggregate `render_object_limit`. A call that would exceed it SHALL fail with `E_CAPACITY` and change nothing. Graphics calls SHALL use the aggregate call bytes and invocation work, without a generic entry ceiling. No per-monitor object limit SHALL be added.

#### Scenario: Aggregate limit reached
- **WHEN** a draw call would raise the number of monitor presentation objects above `render_object_limit`
- **THEN** it fails with `E_CAPACITY` and existing objects stay unchanged
- **AND** after the program destroys objects, new draw calls succeed again.

#### Scenario: Large polygon
- **WHEN** a polygon's vertex list exceeds the aggregate per-call byte allowance
- **THEN** the call fails with `E_LIMIT` before any native object is created.
