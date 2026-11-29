# Admin Dashboard Guide

Located in `admin_dashboard/` and deployable via Firebase Hosting (`firebase deploy --only hosting`).

## Supported Devices
Responsive CSS layout works on Desktop, Tablet, and Android mobile browsers (collapsible drawer below 820px width).

## 17 Modules
1. Overview
2. Player Management (Ban/Unban with re-auth confirmation)
3. Events (Create, Preview, Draft/Schedule/Publish/Pause without APK update)
4. Missions
5. Rewards
6. Shop (Rotating catalog publishing)
7. Skins (Remote skin template catalog publishing)
8. Economy
9. Leaderboards
10. Announcements
11. Notifications
12. Seasons
13. Analytics
14. Game Configuration (Versioned speed, Ad frequency caps)
15. Maintenance (Maintenance mode toggle + message)
16. Audit Logs
17. Admin Management (Super Admin only)

## Security
- Never embeds Firebase service-account JSON or secrets in browser JS.
- Authenticates via Firebase Auth ID Token (`Authorization: Bearer <token>`).
- Includes an explicitly labeled **Local QA Sandbox** mode for offline UI testing without fake backend claims.
