export const ADMIN_MODULES = [
  { id: 'overview', label: '1. Overview', roles: ['super_admin', 'admin', 'event_manager', 'content_manager', 'read_only_analyst'] },
  { id: 'players', label: '2. Player Management', roles: ['super_admin', 'admin', 'read_only_analyst'] },
  { id: 'events', label: '3. Events', roles: ['super_admin', 'admin', 'event_manager', 'read_only_analyst'] },
  { id: 'missions', label: '4. Missions', roles: ['super_admin', 'admin', 'event_manager', 'content_manager', 'read_only_analyst'] },
  { id: 'rewards', label: '5. Rewards', roles: ['super_admin', 'admin', 'event_manager', 'read_only_analyst'] },
  { id: 'shop', label: '6. Shop', roles: ['super_admin', 'admin', 'content_manager', 'read_only_analyst'] },
  { id: 'skins', label: '7. Skins', roles: ['super_admin', 'admin', 'content_manager', 'read_only_analyst'] },
  { id: 'economy', label: '8. Economy', roles: ['super_admin', 'admin', 'read_only_analyst'] },
  { id: 'leaderboards', label: '9. Leaderboards', roles: ['super_admin', 'admin', 'event_manager', 'read_only_analyst'] },
  { id: 'announcements', label: '10. Announcements', roles: ['super_admin', 'admin', 'event_manager', 'content_manager', 'read_only_analyst'] },
  { id: 'notifications', label: '11. Notifications', roles: ['super_admin', 'admin', 'event_manager'] },
  { id: 'seasons', label: '12. Seasons', roles: ['super_admin', 'admin', 'event_manager', 'read_only_analyst'] },
  { id: 'analytics', label: '13. Analytics', roles: ['super_admin', 'admin', 'event_manager', 'content_manager', 'read_only_analyst'] },
  { id: 'config', label: '14. Game Configuration', roles: ['super_admin', 'admin', 'read_only_analyst'] },
  { id: 'maintenance', label: '15. Maintenance', roles: ['super_admin', 'admin'] },
  { id: 'audit', label: '16. Audit Logs', roles: ['super_admin', 'admin', 'read_only_analyst'] },
  { id: 'admins', label: '17. Admin Management', roles: ['super_admin'] }
];

export function canAccessModule(role, moduleId) {
  const mod = ADMIN_MODULES.find((m) => m.id === moduleId);
  return Boolean(mod && mod.roles.includes(role));
}

export function canMutate(role, moduleId) {
  if (role === 'read_only_analyst') return false;
  if (role === 'super_admin') return true;
  if (role === 'admin') return moduleId !== 'admins';
  if (role === 'event_manager') return ['events', 'missions', 'rewards', 'announcements', 'notifications', 'seasons'].includes(moduleId);
  if (role === 'content_manager') return ['missions', 'shop', 'skins', 'announcements'].includes(moduleId);
  return false;
}
