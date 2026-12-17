# Spec Delta

## MODIFIED Requirements

### Requirement: Deterministic bounded admission
Routing, payload ownership and fan-out SHALL be bounded and charged before publication. Incomplete topology proof or request refusal SHALL publish nothing. Payloads SHALL use aggregate message bytes and depth without node, width or individual string ceilings. After admission, each recipient SHALL independently accept or drop its delivery without acknowledgement, retry or recursive dispatch.

#### Scenario: Invalid or oversized broadcast
- **WHEN** a transmission exceeds a published payload, recipient or throughput bound, or cannot establish complete relevant local reachability
- **THEN** it fails before publishing any message and reports a documented diagnostic rather than successful partial routing.

#### Scenario: One full recipient queue
- **WHEN** an otherwise admitted transmission encounters a recipient queue with insufficient capacity
- **THEN** only that delivery is lost and counted, the recipient keeps running, other eligible recipients are processed in deterministic order and the sender receives no retry signal.

#### Scenario: Callback sends another message
- **WHEN** a modem handler transmits a response
- **THEN** receiver callbacks are queued and never execute recursively inside that transmission call.

#### Scenario: Payload over the aggregate boundary
- **WHEN** a valid wide payload fits depth but exceeds message bytes including keys and containers
- **THEN** no recipient receives a prefix and no recipient registers a backlog loss.
