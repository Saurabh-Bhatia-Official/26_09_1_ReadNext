# ReadNext Release and Version Management

## 1. Purpose

Define a repeatable process for building, signing, testing, and publishing ReadNext Android releases.

## 2. Versioning

Use the version format configured in `pubspec.yaml`:

```yaml
version: 1.0.0+1
```

- `1.0.0` is the user-visible version name.
- `1` is the Android version code and must increase for each Play upload.

Document the project's chosen semantic-versioning rules and do not reuse a version code.

## 3. Environments

| Environment | API / services | Data | Purpose |
|---|---|---|---|
| Development | [dev config] | Test data | Local development |
| Staging | [staging config] | Synthetic test data | Release validation |
| Production | [production config] | Real user data | Public release |

Do not package development endpoints, debug credentials, or test secrets in production.

## 4. Build process

Example Flutter command:

```bash
flutter clean
flutter pub get
flutter analyze
flutter test
flutter build appbundle --release
```

Run from the Flutter app directory. Add project-specific flavors and build defines only after verifying their exact names and values.

## 5. Signing and secrets

- Configure Play App Signing where appropriate.
- Store upload keys and passwords outside source control.
- Restrict access to signing credentials.
- Keep encrypted backups in an approved secure location.
- Rotate credentials if exposed.
- Never place backend secrets or private API keys in Flutter client code.

## 6. Release gates

- [ ] Code review complete.
- [ ] Automated tests pass.
- [ ] Release build tested on real devices.
- [ ] Database migration and upgrade tested.
- [ ] Privacy and policy declarations reviewed.
- [ ] Store listing updated.
- [ ] Crash and ANR baseline reviewed.
- [ ] Rollback / mitigation plan prepared.

## 7. Rollout

Record track, rollout percentage, start time, release notes, and approval. Use staged rollout where appropriate. Monitor crash rates, ANRs, user feedback, and backend health before increasing rollout.

## 8. Hotfixes and rollback

Document the procedure for stopping a rollout, publishing a corrected version, and mitigating server-side issues. App version rollback may not be possible for users who have already upgraded; use forward fixes and backward-compatible server changes.

## 9. Release record

| Version | Version code | Commit | Track | Date | Approver | Outcome |
|---|---:|---|---|---|---|---|
| [x.y.z] | [n] | [hash] | [track] | [date] | [name] | [status] |
