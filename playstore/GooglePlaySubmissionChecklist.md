# ReadNext Google Play Submission Checklist

**Release:** [version name / version code]
**Package:** [application ID]
**Target track:** [Internal / Closed / Open / Production]
**Release owner:** [name]

> Confirm current requirements in Play Console and official Android / Google Play policy pages before each release. Requirements and deadlines can change.

## 1. Developer account and app setup

- [ ] Developer account verified and in good standing.
- [ ] App created with correct name, package ID, default language, and category.
- [ ] Developer contact details are current.
- [ ] App access instructions supplied if login or restricted access is required.

## 2. Store listing

- [ ] App name and short description comply with metadata rules.
- [ ] Full description is accurate and does not promise unavailable features.
- [ ] App icon meets current asset specifications.
- [ ] Phone screenshots are genuine and current.
- [ ] Tablet screenshots supplied if tablet support is claimed / required.
- [ ] Feature graphic supplied where required.
- [ ] Promotional video, if used, is accurate and owned/licensed.
- [ ] Support email and website are valid.
- [ ] Privacy policy URL is public, HTTPS, and accessible without login.

## 3. Policy declarations

- [ ] Data safety form completed from release evidence.
- [ ] Content rating questionnaire completed.
- [ ] Ads declaration accurate.
- [ ] App access declaration and reviewer credentials tested.
- [ ] Target audience and age group accurately selected.
- [ ] Families declaration completed if applicable.
- [ ] Permissions and special-access declarations completed if applicable.
- [ ] Account deletion requirements met if users can create accounts.
- [ ] Financial features, health features, news, or other policy-specific declarations reviewed if relevant.
- [ ] Privacy policy and in-app disclosures match actual behavior.

## 4. Technical release

- [ ] Release build uses production configuration.
- [ ] Application ID is final and stable.
- [ ] Version code increased.
- [ ] Android App Bundle generated.
- [ ] App signing configured and signing key backed up securely.
- [ ] Target API level meets the requirement in force on submission date.
- [ ] 64-bit and native library requirements checked where applicable.
- [ ] No debug menus, test credentials, mock data, or development endpoints.
- [ ] Secrets are not embedded in the app bundle.
- [ ] Network security configuration reviewed.
- [ ] App launches and works on supported Android versions.

## 5. Functional QA

- [ ] Fresh install.
- [ ] Upgrade from previous release.
- [ ] Offline launch and offline reading.
- [ ] Import and open supported document formats.
- [ ] Large-file handling and memory behavior.
- [ ] Search, folders, tags, bookmarks, and annotations.
- [ ] Export / share flows.
- [ ] Sync and conflict recovery, if available.
- [ ] Account deletion, if accounts exist.
- [ ] Subscription purchase, restore, and cancellation guidance, if paid features exist.
- [ ] Accessibility and text scaling.
- [ ] Crash and ANR monitoring.

## 6. Review readiness

- [ ] Reviewer account has access and required sample content.
- [ ] Instructions explain how to reach all restricted features.
- [ ] No unavailable service or OTP blocks review.
- [ ] Support team can respond to review questions.
- [ ] Store listing accurately reflects the submitted build.

## 7. Release and monitoring

- [ ] Start with an appropriate testing track.
- [ ] Review pre-launch report and automated test results.
- [ ] Fix high-severity crashes, ANRs, and policy issues.
- [ ] Roll out gradually where available.
- [ ] Monitor crashes, ANRs, reviews, and support reports.
- [ ] Document rollback / hotfix process.

## 8. Release sign-off

QA: [Name / date]
Engineering: [Name / date]
Policy review: [Name / date]
Release approval: [Pending / Approved]
