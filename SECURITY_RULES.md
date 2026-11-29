# Security Rules & Authorization Model

## Principles

1. **Default Deny**: `firebase/firestore.rules` and `firebase/storage.rules` deny all reads and writes unless explicitly matched.
2. **Zero Client Writes to Authoritative State**: Clients cannot write directly to `users`, `wallets`, `transactions`, `inventories`, `upgrades`, `leaderboards`, `events`, `shopCatalog`, `gameConfig`, `adminUsers`, or `adminAuditLogs`.
3. **Server-Side Validation & Transactions**: Every state mutation executes inside Cloud Functions with schema validation, per-user rate limits, idempotency keys, and atomic Firestore transactions.
4. **Admin RBAC**: `adminUsers/{uid}` is checked on the server in `requireAdmin()` before any LiveOps, moderation, or config mutation. Browser UI checks (`admin_dashboard/rbac.js`) are strictly UX helpers; authority resides in Cloud Functions.
