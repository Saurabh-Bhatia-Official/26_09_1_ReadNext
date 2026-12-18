# ReadNext Third-Party SDK and Dependency Disclosure

## 1. Purpose

Maintain a complete inventory of libraries, SDKs, APIs, and service providers included in or used by ReadNext. This supports privacy disclosures, Data safety declarations, security review, and license compliance.

## 2. Dependency inventory

Generate the actual inventory from the current Flutter and backend dependency files. Do not rely on this template as the dependency list.

| Component | Version | Direct / transitive | Purpose | Network/data access | License | Maintainer status |
|---|---|---|---|---|---|---|
| Flutter SDK | [ ] | Platform | App runtime | [ ] | [ ] | [ ] |
| [PDF rendering package] | [ ] | [ ] | Document rendering | [ ] | [ ] | [ ] |
| [Database package] | [ ] | [ ] | Local persistence | [ ] | [ ] | [ ] |
| [Networking package] | [ ] | [ ] | API communication | [ ] | [ ] | [ ] |
| [Authentication SDK] | [ ] | [ ] | Sign-in, if used | [ ] | [ ] | [ ] |
| [Analytics / crash SDK] | [ ] | [ ] | Diagnostics, if used | [ ] | [ ] | [ ] |
| [Billing SDK] | [ ] | [ ] | Purchases, if used | [ ] | [ ] | [ ] |

Add all production dependencies, native Android libraries, backend libraries, and remote services.

## 3. Provider assessment

For each provider, document:
- Legal provider name and product.
- Data fields collected or received.
- Purpose and legal basis, where applicable.
- Data location and subprocessors.
- Retention and deletion behavior.
- Privacy and terms URLs.
- Security certifications or controls, if verified.
- Whether the provider uses data for its own purposes.

## 4. Software supply chain

- [ ] `pubspec.yaml` and `pubspec.lock` reviewed.
- [ ] Gradle dependency tree reviewed.
- [ ] Backend dependency manifests reviewed.
- [ ] Transitive dependencies reviewed.
- [ ] Known vulnerabilities scanned.
- [ ] Licenses and notices generated.
- [ ] Unmaintained or unnecessary packages assessed.
- [ ] SDK behavior checked against privacy policy and Data safety answers.

## 5. Updates

Review the inventory whenever a dependency is added, upgraded, removed, or changes its data practices. Record reviewer and date.

| Date | Change | Privacy / security impact | Approved by |
|---|---|---|---|
| [date] | [change] | [impact] | [name] |
