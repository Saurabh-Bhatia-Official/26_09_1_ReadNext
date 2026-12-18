# ReadNext — Integrations Specification

## 1. Integration principles
Integrations are optional extensions. Core local reading and library functions must remain usable without third-party accounts or network connectivity.

## 2. Integration categories
Potential categories, subject to product approval:
- Device file picker and local storage.
- OS share sheet and document printing.
- Cloud backup providers.
- Email or messaging share targets.
- OCR or document conversion services.
- Analytics or enterprise identity providers.
- MCP-compatible tools, if separately approved.

## 3. Provider definition
For every provider document:
- Provider name and purpose.
- Supported platforms.
- Authentication method.
- Requested scopes and data categories.
- Data residency and retention.
- Rate limits and cost implications.
- Failure and cancellation behavior.
- Revocation and disconnect procedure.

## 4. User consent
Show what data will leave the device, why it is needed, and which provider receives it. Require explicit confirmation before uploading PDF contents or metadata. Do not upload documents as a side effect of ordinary sync.

## 5. Reliability
Use timeouts, bounded retries, idempotency where possible, and clear status reporting. Keep provider-specific code behind adapters so the core domain is not coupled to one vendor.

## 6. Privacy and security
- Store tokens securely.
- Request minimum scopes.
- Support disconnect and credential revocation.
- Avoid sending document contents to analytics.
- Provide a clear user-facing record of backup/export actions.

## 7. Current status
This document defines integration requirements. It does not assert that any particular cloud, email, OCR, analytics, or MCP provider is currently connected.
