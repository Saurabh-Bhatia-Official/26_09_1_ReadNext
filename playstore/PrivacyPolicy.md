# ReadNext Privacy Policy

**Effective date:** [DD Month YYYY]
**Last updated:** [DD Month YYYY]
**Developer / legal entity:** [Developer or company name]
**Contact:** [Privacy contact email]
**Public policy URL:** [HTTPS URL]

> Publication warning: This is a project-specific drafting template, not a verified statement of the shipped app's behavior. Before publishing, inspect the production Flutter app, Android manifest, backend, database, SDKs, hosting, logs, and Play Console declarations. Remove or complete every bracketed field and every statement that does not match the released build.

## 1. Overview

ReadNext is an application for reading and managing PDF and other supported documents. This policy explains what information ReadNext processes, why it is processed, where it is stored, how it is protected, and what choices users have.

## 2. Information the app may process

Complete this section from the actual implementation.

| Data category | Examples | Actual behavior in release |
|---|---|---|
| Account information | Name, email, account ID | [Describe; state if no account exists] |
| User content | PDFs, document names, annotations, bookmarks, tags | [Local-only / uploaded / synced; specify] |
| App activity | Reading progress, recent files, feature usage | [Describe] |
| Device and diagnostics | OS version, app version, crash logs | [Describe SDK and fields] |
| Purchase information | Subscription status, purchase token/entitlement | [Describe; do not claim payment-card access unless true] |
| Support messages | Email address and message content | [Describe] |

Do not list data that the app does not collect. Distinguish information stored only on the device from information transmitted to the developer or service providers.

## 3. How information is used

Information may be used only for the purposes actually implemented, such as:
- Providing document reading, organization, bookmarks, annotations, and search.
- Maintaining account access, if accounts are supported.
- Synchronizing user data across devices, if cloud sync is enabled.
- Processing purchases and restoring entitlements, if subscriptions are offered.
- Diagnosing crashes, preventing abuse, and responding to support requests.

## 4. Storage and synchronization

Describe the actual storage architecture:
- On-device storage: [database, file storage, encryption status, backup behavior].
- Backend storage: [provider, region, categories stored, retention].
- Synchronization: [what is synchronized, when, conflict handling, offline behavior].
- Backups: [provider, schedule, retention, deletion propagation].

If documents remain exclusively on-device, state that clearly only after verifying network traffic and implementation.

## 5. Sharing and service providers

List every third party that receives data, including hosting, analytics, crash reporting, authentication, payment, advertising, email, AI, and synchronization providers.

| Provider | Data received | Purpose | Privacy URL |
|---|---|---|---|
| [Provider] | [Fields] | [Purpose] | [URL] |

Do not state that data is never shared if a service provider receives it. Explain whether providers act on the developer's instructions or use data for their own purposes.

## 6. Permissions

Explain each permission requested by the released Android build and why it is necessary. Prefer Android's Storage Access Framework or Photo Picker where suitable rather than broad storage access. See `PermissionsDeclaration.md`.

## 7. Retention and deletion

Specify retention periods for account records, uploaded documents, logs, backups, support requests, and purchase records. Explain how users can delete local files and request deletion of server-side account data. State any legally required retention exceptions.

## 8. Security

Describe controls that are actually deployed, such as TLS, access controls, secure token storage, database protections, backups, and vulnerability handling. Do not promise absolute security or claim encryption at rest unless verified.

## 9. Children's privacy

State the intended audience and whether ReadNext is directed to children. If children are in scope, obtain legal and policy review and comply with applicable child-safety requirements. Do not make an unsupported age claim.

## 10. International transfers

Identify countries or regions where data is stored or processed and explain applicable safeguards where required: [Complete].

## 11. User choices and rights

Explain how users can access, correct, export, or delete their information, withdraw optional permissions, and contact the developer. Provide the actual in-app and web routes.

## 12. Changes to this policy

Explain how material changes will be communicated and update the effective date.

## 13. Contact

**Developer:** [Name]
**Email:** [Privacy/support email]
**Address, if required:** [Business address]

---
## Release approval checklist

- [ ] Every data category matches the production build and SDK behavior.
- [ ] All processors and third-party SDKs are listed.
- [ ] Retention and deletion statements match backend and backup behavior.
- [ ] Public HTTPS URL works without login and is accessible.
- [ ] The same policy is linked in the app and Play Console.
- [ ] Legal review completed where appropriate.
