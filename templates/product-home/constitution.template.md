# {{PRODUCT_NAME}} constitution

Global rules for every service in {{PRODUCT_NAME}}. Local spoke constitutions may add rules but never relax these.
Replace every _italic placeholder_; delete none of the headings (the compliance linter checks them).

## Service Boundaries

_Which service owns which data and capability. No service reads another service's database directly._

| Service | Owns | Exposes |
| --- | --- | --- |
| _service-name_ | _data and capabilities_ | _APIs and events_ |

## API and Event Contract Standards

- HTTP APIs are described in OpenAPI 3.1; RPC in Protobuf; events and payloads in JSON Schema.
- Contracts live in `specs/<feature-id>/contracts/` in this hub and are locked once a spec is `ready-for-issues`.
- Breaking changes require a new version path (`/v2/...`) or a new event type.
- _Naming, pagination, error format, idempotency keys, versioning rules._

## Security and Auth

- _Authentication method between clients and services, and between services._
- No secrets in code, config files or logs. Secrets come from _secret store_.
- _Authorization model and who may call what._

## PII and Logging

- Never log PII: _list fields (email, name, phone, address, payment data, tokens)_.
- Redact before logging; structured JSON logs only.
- _Retention and access rules._

## Non-Functional Requirements

- _Latency targets, availability, throughput, data residency, accessibility._

## Contract-First Workflow Gates

1. No implementation starts before the spec is `ready-for-issues` and contracts pass `verify-contracts.yml`.
2. Every spoke PR carries `Feature-ID` and `Hub-Spec-SHA` and must pass the PR quality gate.
3. Existing tests are never weakened without an authorized entry in `plan.md`.
4. Agents stop and escalate after `max_ci_retries` failures.
