# 7. Security & RBAC Documentation

- **Password Hashing:** Backend uses `BCryptPasswordEncoder(12)` (`SecurityConfig.java`). Local offline SQLite auth uses salted SHA-256 (`ReadNextDatabase.hashPassword`). Plaintext passwords are never stored.
- **Session Tokens:** Backend issues HMAC-SHA JWT tokens (`JwtService.java`) signed with `READNEXT_TOKEN_SECRET` (minimum 32 bytes). All non-auth endpoints require a valid bearer token verified by `JwtAuthFilter`.
- **Role-Based Access Control (RBAC):** Users carry `role` (`USER`, `MANAGER`, `ADMIN`, `ENTERPRISE_ADMIN`) and `plan` (`FREE`, `PRO`).
- **Subscription Enforcement:** Every Pro endpoint on Spring Boot calls `SubscriptionService.requireProPlan(userId, featureName)` and returns HTTP `402 Payment Required` (`PRO_PLAN_REQUIRED`) if downgraded or unsubscribed.
- **Data Preservation Guarantee:** Downgrading from Pro to Free updates only `subscriptions` and `users.plan` while keeping all documents, folders, bookmarks, highlights, notes, and annotations intact.
- **PDF Encryption:** Standard 128-bit user/owner password protection and `AccessPermission` flags (`print`, `copy`, `modify`) are applied server-side via Apache PDFBox `StandardProtectionPolicy`.
