# ReadNext Accessibility Compliance

## 1. Objective

Make ReadNext usable by people with different visual, motor, hearing, and cognitive needs. This is an engineering and QA checklist, not a certification claim.

## 2. Visual accessibility

- [ ] Text can scale with Android font settings.
- [ ] Layout remains usable at large font and display sizes.
- [ ] Text and controls have sufficient contrast.
- [ ] Color is not the only way information is communicated.
- [ ] Focus indicators and selected states are visible.
- [ ] Icons have readable labels where needed.
- [ ] PDF page zoom does not make app controls inaccessible.

## 3. Screen readers and semantics

- [ ] Interactive controls have meaningful accessible names.
- [ ] Buttons expose role and state.
- [ ] Decorative images are excluded from accessibility focus.
- [ ] Reading order follows the visual structure.
- [ ] Dialogs announce title and purpose.
- [ ] Errors and status changes are announced.
- [ ] Custom PDF controls can be operated with TalkBack where feasible.

## 4. Motor accessibility

- [ ] Tap targets are sufficiently large and spaced.
- [ ] Core tasks do not depend only on gestures.
- [ ] Alternatives exist for swipe, drag, or pinch interactions where practical.
- [ ] Time-limited actions can be extended or repeated.
- [ ] Keyboard and switch access are tested where supported.

## 5. Cognitive accessibility

- [ ] Labels are clear and consistent.
- [ ] Destructive actions require confirmation and offer undo where appropriate.
- [ ] Error messages explain recovery steps.
- [ ] Navigation is predictable.
- [ ] Complex workflows are broken into understandable steps.

## 6. Testing

Test with:
- Android TalkBack.
- Android font and display scaling.
- High-contrast / color correction settings where available.
- Keyboard navigation.
- Automated accessibility scanners.
- Users with accessibility needs, where possible.

## 7. Known limitations and remediation

| Issue | Impact | Priority | Owner | Target date | Status |
|---|---|---|---|---|---|
| [Issue] | [Impact] | [High/Med/Low] | [Name] | [Date] | [Status] |

## 8. Sign-off

Build: [version]
Tester: [name]
Date: [date]
Result: [Pass / Conditional / Fail]
