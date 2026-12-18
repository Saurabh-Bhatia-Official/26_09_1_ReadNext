# ReadNext Google Play Data Safety Declaration

**Purpose:** Internal evidence and preparation document for completing the Data safety form in Play Console.

> This is not the Play Console form and must not be submitted as an unverified declaration. Determine the answers from the production APK/AAB, source code, network behavior, backend, SDK documentation, and vendor contracts. Data processed only on-device may be treated differently from data transmitted off-device; apply Google's current definitions carefully.

## 1. Release identification

- App: ReadNext
- Android package name: [package name]
- Version name / code: [version]
- Build date: [date]
- Review owner: [name]
- Evidence location: [links to manifest, SDK inventory, network test, backend schema]

## 2. Data inventory

Complete every row based on actual behavior.

| Data type / category | Collected? | Shared? | Required or optional? | Purpose | Retention |
|---|---|---|---|---|---|
| Name | [Yes/No] | [Yes/No] | [ ] | [ ] | [ ] |
| Email address | [ ] | [ ] | [ ] | [ ] | [ ] |
| User IDs | [ ] | [ ] | [ ] | [ ] | [ ] |
| Documents and files | [ ] | [ ] | [ ] | [ ] | [ ] |
| Photos / videos | [ ] | [ ] | [ ] | [ ] | [ ] |
| App interactions | [ ] | [ ] | [ ] | [ ] | [ ] |
| Search / reading activity | [ ] | [ ] | [ ] | [ ] | [ ] |
| Crash logs / diagnostics | [ ] | [ ] | [ ] | [ ] | [ ] |
| Device identifiers | [ ] | [ ] | [ ] | [ ] | [ ] |
| Purchase history / subscription status | [ ] | [ ] | [ ] | [ ] | [ ] |
| Other | [ ] | [ ] | [ ] | [ ] | [ ] |

Add rows for every applicable Google Play data type and subcategory. Do not assume the list above is exhaustive.

## 3. Collection and sharing assessment

For each SDK and backend endpoint, record:
- Data fields transmitted.
- Trigger and frequency.
- Recipient and processing purpose.
- Whether the data is encrypted in transit.
- Whether the data is optional.
- Whether the user can request deletion.
- Whether a service provider shares data onward.

## 4. Security practices

Verify and record:
- Encryption in transit (for example, HTTPS/TLS).
- Encryption at rest, if implemented.
- Authentication and authorization.
- Secure credential/token storage.
- Access restrictions and audit logs.
- Vulnerability response process.
- Account and data deletion process.

Only claim a security practice if it is implemented and applicable to the data declared.

## 5. Independent security review

Record whether the app has an independent security review or recognized security certification. Do not claim certification without evidence.

## 6. SDK and endpoint inventory

| Component | Version | Data accessed/transmitted | Recipient | Policy URL | Verified |
|---|---|---|---|---|---|
| [Flutter package / SDK] | [ ] | [ ] | [ ] | [ ] | [ ] |
| [Backend / hosting] | [ ] | [ ] | [ ] | [ ] | [ ] |
| [Analytics / crash SDK] | [ ] | [ ] | [ ] | [ ] | [ ] |
| [Billing SDK] | [ ] | [ ] | [ ] | [ ] | [ ] |

## 7. Evidence required before submission

- [ ] AndroidManifest.xml and merged manifest reviewed.
- [ ] Runtime permission flows reviewed.
- [ ] Flutter dependencies and transitive SDKs inventoried.
- [ ] Network traffic tested on a clean install and signed release build.
- [ ] Backend request logs and database fields reviewed.
- [ ] Analytics, crash reporting, ads, AI, and payment integrations reviewed.
- [ ] Privacy policy matches actual practices.
- [ ] Data deletion behavior tested.
- [ ] Play Console form reviewed by release owner.

## 8. Sign-off

Prepared by: [Name]
Reviewed by: [Name]
Date: [Date]
Build reviewed: [Version / commit]
Approval: [Pending / Approved]
