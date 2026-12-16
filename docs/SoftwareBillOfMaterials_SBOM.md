# ReadNext Software Bill of Materials (SBOM)

## 1. Purpose
Maintain an accurate inventory of software components included in ReadNext releases. This document is a process and summary template; attach a machine-generated SBOM for each release.

## 2. Release identification
- Product: ReadNext
- Version: [Version]
- Android package: [Application ID]
- Source commit: [Commit hash]
- Build date: [Date]
- Build environment: [CI / workstation]
- SBOM format: [CycloneDX / SPDX]
- SBOM artifact: [File path / release URL]
- Generator and version: [Tool]

## 3. Component inventory

| Component | Version | Ecosystem | Direct / transitive | License | Source |
|---|---|---|---|---|---|
| Flutter SDK | [ ] | Flutter | Platform | [ ] | [ ] |
| Dart packages | [Generate from pubspec.lock] | Pub | Mixed | [ ] | [ ] |
| Android Gradle dependencies | [Generate from Gradle] | Maven | Mixed | [ ] | [ ] |
| Backend dependencies | [Generate from Maven/Gradle] | Java | Mixed | [ ] | [ ] |
| Native libraries | [Generate from bundle] | Android | Mixed | [ ] | [ ] |
| Third-party services | [Inventory] | Service | N/A | Contract | [ ] |

Do not manually guess versions or licenses. Generate the inventory from the exact release commit and build artifacts.

## 4. Generation workflow

Suggested starting points; verify tool installation and current syntax before use.

```bash
# Flutter dependency lockfile
flutter pub get

# Backend dependency tree (Maven project)
./mvnw dependency:tree

# Inspect Gradle dependencies (Android project)
./gradlew :app:dependencies
```

Use a maintained SBOM generator that supports the project's ecosystems and output format. Generate SBOMs for both the Flutter/Android application and backend. Where feasible, generate a bundle-level SBOM from the final release artifact.

## 5. Vulnerability assessment

| Component | Advisory / CVE | Severity | Affected version | Fixed version | Action | Status |
|---|---|---|---|---|---|---|
| [Component] | [ID] | [Severity] | [Version] | [Version] | [Action] | [Open/Closed] |

Record scan date, scanner, database freshness, and any accepted risk. A clean scan does not guarantee absence of vulnerabilities.

## 6. License compliance
- Review direct and transitive licenses.
- Preserve required copyright and attribution notices.
- Confirm compatibility with distribution and commercial use.
- Include required open-source notices in the app where applicable.
- Obtain legal review for ambiguous or restrictive licenses.

## 7. Release gate
- [ ] SBOM generated from exact release commit.
- [ ] Versions match lockfiles and release artifact.
- [ ] Transitive dependencies included.
- [ ] Vulnerability scan reviewed.
- [ ] License obligations reviewed.
- [ ] SBOM archived with release evidence.
- [ ] Material dependency changes reviewed before release.

## 8. Ownership
SBOM owner: [Name]
Security reviewer: [Name]
Last updated: [Date]
