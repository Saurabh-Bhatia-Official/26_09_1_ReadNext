# ReadNext Android Compatibility and Device Support

## 1. Support policy

- Minimum Android version: [verified minSdk / user-facing minimum]
- Target Android API: [value for this release]
- Tested Android versions: [list]
- Supported device classes: [phones / tablets / foldables]
- Supported CPU architectures: [from release bundle]
- Supported languages: [list]

Do not advertise a minimum version or device capability until confirmed from the release configuration and testing.

## 2. Device test matrix

| Device class | Android version | Screen size / density | Test status | Notes |
|---|---|---|---|---|
| Small phone | [ ] | [ ] | [ ] | [ ] |
| Standard phone | [ ] | [ ] | [ ] | [ ] |
| Large phone | [ ] | [ ] | [ ] | [ ] |
| Tablet | [ ] | [ ] | [ ] | [ ] |
| Foldable | [ ] | [ ] | [ ] | [ ] |

## 3. Functional compatibility

Test:
- App install, launch, upgrade, and uninstall.
- Document picker and URI permissions.
- PDF rendering and navigation.
- Large documents and memory pressure.
- Text scaling, display scaling, and orientation.
- Split-screen and multi-window, if supported.
- Keyboard, stylus, and external input, if supported.
- Offline operation and interrupted network.
- File sharing and export.
- Database migrations across supported versions.

## 4. Performance and stability

Record cold start, document-open time, scrolling performance, memory usage, battery impact, crash rate, and ANRs for representative devices. Define measurable project targets: [complete].

## 5. Accessibility and localization

Check TalkBack, focus order, labels, contrast, font scaling, RTL layouts if supported, and translated UI overflow.

## 6. Play device catalog

Review Play Console device catalog exclusions and compatibility warnings for each release. Explain any intentional exclusions.

## 7. Sign-off

Test owner: [name]
Test date: [date]
Build: [version / commit]
Known limitations: [list]
