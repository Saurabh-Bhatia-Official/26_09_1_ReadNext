# ReadNext App Access Instructions for Google Play Review

**App version:** [version]
**Package:** [package name]
**Review contact:** [email]

> Complete this document only if the app requires sign-in, membership, invitation, or other restricted access. Supply credentials through the appropriate Play Console App access section, not in public documentation or source control.

## 1. Access requirement

- Does the app require sign-in? [Yes / No]
- Are any features restricted? [Describe]
- Is an account creation flow available to reviewers? [Steps]
- Does access require OTP, email verification, invitation, or subscription? [Explain]

## 2. Reviewer access

Use Play Console's secure app-access credential fields for:
- Username / email: [enter in Play Console]
- Password: [enter in Play Console]
- OTP / bypass instructions: [securely provide if supported]

Never commit reviewer credentials to Git or publish them in the repository.

## 3. Review steps

1. Install ReadNext from the review track.
2. Launch the app.
3. Sign in using the credentials supplied in Play Console.
4. Open [feature].
5. Follow [steps] to test [restricted functionality].
6. To test document workflows, use the supplied non-sensitive sample document or these steps: [instructions].

## 4. Regional and network restrictions

Explain any location, IP, device, or network restrictions and provide a review-compatible method. Do not require the reviewer to contact the developer for routine access.

## 5. Subscription access

If paid features exist, explain how the reviewer can access them using Play Console-supported review mechanisms. Do not rely on a real payment by the reviewer unless explicitly required and supported by the review process.

## 6. Troubleshooting

Contact: [review support email]
Expected response window: [business hours / timeframe]
Known limitations: [none / list]

## 7. Verification checklist

- [ ] Credentials work on a clean install.
- [ ] Credentials do not expire during review.
- [ ] OTP or MFA process is reviewable.
- [ ] All restricted features can be reached.
- [ ] Sample data is non-sensitive.
- [ ] Instructions match the current submitted build.
