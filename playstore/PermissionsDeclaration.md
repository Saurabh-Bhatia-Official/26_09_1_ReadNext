# ReadNext Android Permissions Declaration

**Package name:** [package name]
**Manifest reviewed:** [date / commit]
**Release version:** [version]

> The permissions below are candidates to inspect, not a claim that ReadNext requests them. The final list must be generated from the merged release manifest, including permissions added by dependencies.

## 1. Permission inventory

| Permission | Present in merged manifest? | Feature requiring it | User-facing explanation | Runtime? | Alternative / minimization |
|---|---|---|---|---|---|
| Internet | [ ] | Backend/sync, if used | [ ] | No | No network if fully offline |
| Notifications | [ ] | Reminders or sync status, if used | [ ] | Yes on relevant Android versions | In-app status |
| Camera | [ ] | Scan/import, if implemented | [ ] | Yes | System document scanner |
| Microphone | [ ] | Voice feature, if implemented | [ ] | Yes | Remove if unused |
| Read media images | [ ] | Image import, if needed | [ ] | Yes on relevant versions | Android Photo Picker |
| Read media video | [ ] | Video import, if needed | [ ] | Yes on relevant versions | Android Photo Picker |
| Legacy external storage | [ ] | Legacy file access | Depends on target SDK | Storage Access Framework |
| Manage external storage | [ ] | Broad file management | Special access | SAF / MediaStore; avoid unless core use case qualifies |

Add every permission from the merged manifest, including vendor-specific permissions.

## 2. Document access approach

Prefer Android's Storage Access Framework (`ACTION_OPEN_DOCUMENT`, `ACTION_CREATE_DOCUMENT`) or Photo Picker for user-selected files. Explain whether ReadNext copies a selected document into app-private storage or retains a URI grant. Ensure behavior remains correct after app restart and device reboot where applicable.

## 3. Runtime permission UX

For each runtime permission:
1. Request it only when the user invokes the feature that needs it.
2. Explain the feature benefit before requesting access.
3. Handle denial without crashing.
4. Provide a useful fallback.
5. Do not repeatedly prompt after a permanent denial.
6. Avoid requesting unrelated permissions.

## 4. Special and restricted permissions

Review whether the app uses broad storage access, all-files access, accessibility services, exact alarms, foreground services, package visibility, or other restricted capabilities. Confirm the permission is necessary for the app's core function and meets current Google Play policy before requesting it.

## 5. Manifest review commands

Run from the Android project root:

```bash
# Inspect source manifest
cat android/app/src/main/AndroidManifest.xml

# Build a release bundle
flutter build appbundle --release

# Inspect the merged manifest using Android Studio's APK/App Bundle tools
# Also inspect the manifest-merger report under the app build outputs.
```

Use Android Studio / Gradle outputs for the actual merged manifest; the source manifest alone is not sufficient.

## 6. Sign-off

- [ ] No unused permissions remain.
- [ ] Each permission maps to a released feature.
- [ ] Runtime permission rationale and denial flow tested.
- [ ] Play Console declarations match the merged manifest.
- [ ] Restricted permission eligibility confirmed.
