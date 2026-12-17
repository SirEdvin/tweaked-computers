# Spec Delta

## MODIFIED Requirements

### Requirement: Per-device databases and bounded data
Each physical KV peripheral SHALL own an independent database shared by all authorized computers. Keys, string values and hash fields/values SHALL be byte strings. Live bytes, snapshot bytes, call bytes and command arity SHALL remain explicit and queryable. There SHALL be no separate key, value, field, hash-size or entry-count ceilings.

#### Scenario: Separate devices are not one database
- **WHEN** a computer writes a key to one database peripheral
- **THEN** another database peripheral remains unchanged even when both are on the same wire network.

#### Scenario: Reject nonstring values
- **WHEN** a program attempts to store a number, boolean, table or function directly as a Redis value
- **THEN** the operation reports an argument error without coercion or mutation.

#### Scenario: Charge the whole live database
- **WHEN** a single byte string exceeds the former value ceiling or a hash has many small fields
- **THEN** a valid command within live, operation and work allowances succeeds, including keys with embedded NUL
- **AND** each key, field, value, container and expiry record costs positive space even for empty strings.

### Requirement: Command-level atomicity and defensive reads
Each command SHALL fully validate arguments, types, capacity and required work before publishing its mutation. Returned hashes SHALL be independent copies. Failed commands MUST NOT partially add fields, clear previous content or renew/remove existing deadlines.

#### Scenario: Multi-field write exceeds capacity
- **WHEN** a multi-field HSET would exceed the aggregate live byte allowance
- **THEN** none of its field updates is published and the original TTL is retained.

#### Scenario: Mutate hash readback
- **WHEN** a caller changes the table returned by HGETALL
- **THEN** the stored database remains unchanged.

#### Scenario: Complete transfer at capacity
- **WHEN** authorized callers inspect, read back, save, mine and restore a database exactly at live capacity with no elapsed expiry
- **THEN** all bytes and deadlines survive, including a full hash returned without truncation
- **AND** a replacement that would exceed capacity by one byte leaves content and deadlines unchanged.
