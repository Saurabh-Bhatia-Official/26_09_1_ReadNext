# ReadNext Account Deletion Policy

**Last updated:** [DD Month YYYY]
**Account deletion URL:** [Public HTTPS URL]
**Support email:** [Email]

> Complete this policy only after confirming whether the released app allows users to create accounts. If accounts can be created, implement both an in-app deletion path and an external web request path as required by Google Play policy.

## 1. Scope

This policy explains how a ReadNext user can request deletion of their account and associated data.

**Account model:** [No account / optional account / required account]
**In-app deletion path:** [Settings → Account → Delete account, or exact route]
**External deletion request:** [URL and steps]

## 2. What deletion does

Specify exactly what is deleted:
- Account profile and authentication identifiers.
- Cloud-synchronized documents and attachments, if stored by ReadNext.
- Bookmarks, annotations, tags, folders, and reading progress stored on the server.
- Support or activity records, where deletion is permitted.

Clearly distinguish local files stored on the user's device from server-side data. Explain whether uninstalling the app deletes local data and do not treat uninstalling as account deletion.

## 3. How to request deletion

### In the app
1. Open ReadNext.
2. Open [exact Settings location].
3. Select **Delete account**.
4. Review the consequences.
5. Complete [password re-entry / verification / confirmation] if implemented.

### On the web
1. Visit [public deletion URL].
2. Enter [minimum required account identifier].
3. Complete identity verification.
4. Submit the request.
5. Receive confirmation at [verified contact method].

The external route must remain available even if the user has uninstalled the app.

## 4. Processing timeline

- Request acknowledgement: [time].
- Deletion completion target: [time].
- Backup expiration: [time].
- Exceptions / retained records: [specific legal, security, transaction, or fraud-prevention requirements].

Do not invent a timeline. Confirm it against backend jobs, backup retention, and operational capability.

## 5. Data retained

List any data that may be retained after deletion, the reason, and retention period. Examples may include legally required transaction records, security logs, or records needed to resolve disputes. Retain only what is necessary and explain the reason.

## 6. Subscriptions

Explain that deleting a ReadNext account may not cancel a Google Play subscription. Provide instructions to cancel through Google Play subscriptions and describe entitlement handling.

## 7. Verification and abuse prevention

Explain how identity is verified without collecting unnecessary additional data. Provide a route for users who cannot access their account.

## 8. Contact

[Support email]
[Developer / legal entity]
[Public deletion request URL]

## Implementation checklist

- [ ] In-app account deletion works end to end.
- [ ] Public web deletion request page works without app installation.
- [ ] User identity is verified appropriately.
- [ ] Associated data and third-party processors are covered.
- [ ] Backups expire according to a documented schedule.
- [ ] Subscription cancellation is explained separately.
- [ ] Play Console declaration matches the implementation.
