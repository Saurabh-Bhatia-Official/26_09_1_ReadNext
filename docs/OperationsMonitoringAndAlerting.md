# ReadNext Operations, Monitoring and Alerting

## 1. Purpose
Define how the team monitors the health, performance, availability, and security of ReadNext's released components.

Separate on-device behavior from backend services. If a service or monitoring provider is not deployed, mark it as not applicable rather than implying it exists.

## 2. Components in scope

| Component | Deployment / location | Monitoring method | Owner |
|---|---|---|---|
| Flutter Android app | User devices / Play | Crash and ANR reports, if configured | [Owner] |
| Flutter web, if released | [Hosting] | Availability and client errors | [Owner] |
| Spring Boot API | [Hosting] | Health checks, metrics, structured logs | [Owner] |
| PostgreSQL | [Provider] | Availability, connections, storage, backups | [Owner] |
| File/object storage, if used | [Provider] | Availability, capacity, error rate | [Owner] |
| Sync workers / scheduled jobs | [Runtime] | Queue depth, retry rate, failures | [Owner] |
| Third-party services | [Providers] | Provider status and error rates | [Owner] |

## 3. Key service indicators

Set targets only after establishing a baseline.

| Indicator | Definition | Target | Alert threshold |
|---|---|---|---|
| API availability | Successful health checks / total checks | [ ] | [ ] |
| API latency | p50 / p95 / p99 response time | [ ] | [ ] |
| API error rate | 5xx and relevant 4xx rates | [ ] | [ ] |
| Crash-free users/sessions | Per configured crash tool | [ ] | [ ] |
| ANR rate | Android ANR rate | [ ] | [ ] |
| Sync failure rate | Failed operations / attempted operations | [ ] | [ ] |
| Database capacity | Storage and connection utilization | [ ] | [ ] |
| Backup success | Successful scheduled backups | [ ] | [ ] |

## 4. Logging requirements
- Use structured logs with timestamps, severity, component, and correlation/request ID.
- Do not log passwords, access tokens, document contents, private keys, or unnecessary personal data.
- Restrict access to production logs.
- Define log retention and deletion.
- Ensure client and server errors do not expose internal stack traces to users.

## 5. Alerts and escalation

| Alert | Severity | Initial owner | Escalation route |
|---|---|---|---|
| API unavailable | [Critical/High] | [Owner] | [Route] |
| Database unavailable | [Critical/High] | [Owner] | [Route] |
| Elevated crash / ANR rate | [High] | [Owner] | [Route] |
| Sync backlog / repeated failures | [Medium/High] | [Owner] | [Route] |
| Backup failure | [High] | [Owner] | [Route] |
| Security alert | [Critical/High] | [Security owner] | [Route] |

Define coverage hours and response targets that the team can actually support.

## 6. Runbooks
Maintain runbooks for:
- API outage.
- Database connection or capacity issue.
- Failed migration.
- Sync backlog or conflict spike.
- Storage outage.
- Elevated crash / ANR rate.
- Suspected data exposure.
- Failed backup or restore.

Each runbook should include symptoms, checks, safe mitigation, escalation, recovery validation, and communication steps.

## 7. Operational review
Review metrics, incidents, capacity, dependency health, and backup results at a defined cadence. Record action owners and due dates.

## 8. Sign-off
Operations owner: [Name]
Last reviewed: [Date]
Monitoring providers configured: [List / none]
