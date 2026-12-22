# ReadNext — Production Deployment Runbook

## Purpose
Provide a repeatable, approved process for deploying a ReadNext release.

## Before deployment
- [ ] Release version and commit are approved.
- [ ] Required tests and security checks have passed.
- [ ] Release notes and known issues are prepared.
- [ ] Database migrations are reviewed and tested.
- [ ] Backup/recovery readiness is confirmed where applicable.
- [ ] Secrets and environment variables are verified.
- [ ] Monitoring and support owners are available.

## Deployment record
Version: [ ]
Commit/tag: [ ]
Deployment window: [ ]
Release owner: [ ]
Approver: [ ]

## Deployment steps
1. Announce the deployment window.
2. Confirm current production health.
3. Take/verify required backups.
4. Deploy backend/API changes in the approved order.
5. Apply compatible database migrations.
6. Deploy the client release through the approved distribution channel.
7. Run smoke tests for sign-in, library, document opening, and other critical flows.
8. Check logs, error rates, and service health.
9. Record outcome and notify stakeholders.

## Stop conditions
Stop and invoke the rollback/recovery runbook if data integrity, authentication, critical reading, or service availability is compromised.

## Post-deployment
Record versions, migration IDs, test evidence, incidents, and follow-up actions.
