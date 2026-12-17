# Spec Delta

## MODIFIED Requirements

### Requirement: Existing event lifecycle and pressure semantics
Dashboard subscriptions and pending clicks SHALL follow existing run retirement, queue-capacity and cancellation rules. New clicks SHALL NOT accumulate for suspended, stopped or faulted computers. Delivery to one subscriber SHALL NOT depend on another subscriber's handler succeeding. No unbounded private click backlog or automatic retry of a delivered action SHALL be introduced.

#### Scenario: Full recipient queue
- **WHEN** one recipient's queue cannot accept a click but another recipient can
- **THEN** the full recipient counts the incoming click as lost, keeps running and retains its earlier queue; the other receives its click without waiting for a retry.

#### Scenario: Writer stops
- **WHEN** a configuring program stops
- **THEN** its subscriptions retire but the shared dashboard model and chart histories remain.
