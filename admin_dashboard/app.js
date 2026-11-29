import { ADMIN_MODULES, canAccessModule, canMutate } from './rbac.js';

const state = {
  mode: 'unconnected', // 'firebase' | 'sandbox'
  baseUrl: '',
  idToken: '',
  role: 'read_only_analyst',
  actorUid: '',
  reauthenticatedAt: 0,
  activeModule: 'overview',
  snapshot: {
    overview: { totalPlayers: 0, publishedEvents: 0, openReports: 0, openTickets: 0 },
    users: [],
    events: [],
    missions: [],
    shopCatalog: [],
    skins: [],
    announcements: [],
    reports: [],
    tickets: [],
    auditLogs: [],
    gameConfig: { configVersion: 1, baseRunSpeed: 13.5, maxRunSpeed: 28.0, interstitialFrequency: 3, maintenanceMode: false, maintenanceMessage: '' },
    admins: []
  }
};

const $ = (id) => document.getElementById(id);

function escapeHtml(str) {
  return String(str ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}

async function callBackend(fnName, payload = {}) {
  if (state.mode === 'sandbox') {
    return handleSandboxCall(fnName, payload);
  }
  const url = `${state.baseUrl.replace(/\/$/, '')}/${fnName}`;
  const res = await fetch(url, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${state.idToken}`
    },
    body: JSON.stringify({ data: payload })
  });
  const json = await res.json();
  if (!res.ok || json.error) {
    throw new Error(json.error?.message || `HTTP ${res.status}`);
  }
  return json.result ?? json.data ?? json;
}

function handleSandboxCall(fnName, payload) {
  const now = Date.now();
  const audit = (action, target, details = {}) => {
    state.snapshot.auditLogs.unshift({
      logId: `aud_${now}`,
      actorUid: state.actorUid,
      action,
      target,
      details,
      timestamp: now
    });
  };
  if (fnName === 'publishEvent') {
    const ev = { ...payload, eventId: payload.eventId || `ev_${now}`, publicationState: payload.publicationState || 'published' };
    const idx = state.snapshot.events.findIndex((e) => e.eventId === ev.eventId);
    if (idx >= 0) state.snapshot.events[idx] = ev; else state.snapshot.events.unshift(ev);
    state.snapshot.overview.publishedEvents = state.snapshot.events.filter((e) => e.publicationState === 'published').length;
    audit('publishEvent', `events/${ev.eventId}`, { publicationState: ev.publicationState });
    return { event: ev };
  }
  if (fnName === 'publishGameConfig') {
    state.snapshot.gameConfig = {
      ...state.snapshot.gameConfig,
      ...payload,
      configVersion: Number(state.snapshot.gameConfig.configVersion || 1) + 1
    };
    audit('publishGameConfig', 'gameConfig/active', { configVersion: state.snapshot.gameConfig.configVersion });
    return { config: state.snapshot.gameConfig };
  }
  if (fnName === 'sendAnnouncement') {
    const ann = { announcementId: `ann_${now}`, ...payload, active: true, createdAt: new Date(now).toISOString() };
    state.snapshot.announcements.unshift(ann);
    audit('sendAnnouncement', `announcements/${ann.announcementId}`, { title: ann.title });
    return { announcement: ann };
  }
  if (fnName === 'publishShopRotation') {
    for (const item of (payload.items || [])) {
      const idx = state.snapshot.shopCatalog.findIndex((x) => x.id === item.id);
      if (idx >= 0) state.snapshot.shopCatalog[idx] = item; else state.snapshot.shopCatalog.push(item);
    }
    audit('publishShopRotation', 'shopRotations/latest', { count: (payload.items || []).length });
    return { ok: true };
  }
  if (fnName === 'moderatePlayer') {
    const u = state.snapshot.users.find((x) => x.uid === payload.targetUid);
    if (u && (payload.action === 'ban' || payload.action === 'unban')) u.banned = payload.action === 'ban';
    audit(`player_${payload.action}`, `users/${payload.targetUid}`, payload);
    return { ok: true };
  }
  if (fnName === 'manageAdminRole') {
    const idx = state.snapshot.admins.findIndex((a) => a.uid === payload.targetUid);
    const rec = { uid: payload.targetUid, role: payload.role, active: payload.active !== false };
    if (idx >= 0) state.snapshot.admins[idx] = rec; else state.snapshot.admins.push(rec);
    audit('manageAdminRole', `adminUsers/${payload.targetUid}`, rec);
    return rec;
  }
  return state.snapshot;
}

function seedSandboxSnapshot() {
  state.snapshot = {
    overview: { totalPlayers: 2, publishedEvents: 1, openReports: 1, openTickets: 1 },
    users: [
      { uid: 'player_001', username: 'SkyAce', playerLevel: 12, completedLevels: 18, highestScore: 14200, banned: false },
      { uid: 'player_002', username: 'NeonRunner', playerLevel: 5, completedLevels: 7, highestScore: 4900, banned: false }
    ],
    events: [
      { eventId: 'spring_sprint', name: 'Spring Sprint', description: 'Collect coins and climb the event board!', type: 'Seasonal', publicationState: 'published', startTimestamp: new Date(Date.now() - 3600000).toISOString(), endTimestamp: new Date(Date.now() + 86400000 * 5).toISOString() }
    ],
    missions: [
      { missionId: 'daily_coins_50', cadence: 'daily', title: 'Coin Collector', target: 50, rewardCurrency: 'coins', rewardAmount: 250 }
    ],
    shopCatalog: [
      { id: 'skin_solar_flare', category: 'Skins', name: 'Solar Flare Suit', currency: 'coins', price: 1200, available: true },
      { id: 'util_shield', category: 'Utilities', name: 'Energy Shield x1', currency: 'coins', price: 100, available: true }
    ],
    skins: [
      { id: 'sky_runner', name: 'Sky Runner', rarity: 'Common', currency: 'coins', price: 0, available: true },
      { id: 'solar_flare', name: 'Solar Flare', rarity: 'Rare', currency: 'coins', price: 1200, available: true }
    ],
    announcements: [
      { announcementId: 'ann_welcome', title: 'Welcome to Season 1', body: 'Remote LiveOps is active.', active: true, createdAt: new Date().toISOString() }
    ],
    reports: [{ reportId: 'rep_1', targetUid: 'player_002', reason: 'Suspicious name', status: 'open' }],
    tickets: [{ ticketId: 'tkt_1', uid: 'player_001', subject: 'Restore purchase question', status: 'open' }],
    auditLogs: [{ logId: 'aud_init', actorUid: 'sandbox_admin', action: 'sandbox_initialized', target: 'system', timestamp: Date.now() }],
    gameConfig: { configVersion: 1, baseRunSpeed: 13.5, maxRunSpeed: 28.0, interstitialFrequency: 3, maintenanceMode: false, maintenanceMessage: '' },
    admins: [{ uid: 'sandbox_admin', role: state.role, active: true }]
  };
}

function requireReauth() {
  if (Date.now() - state.reauthenticatedAt < 300_000) return true;
  const confirmed = window.confirm('Sensitive action requires re-authentication confirmation. Confirm identity to proceed?');
  if (confirmed) state.reauthenticatedAt = Date.now();
  return confirmed;
}

function renderNav() {
  const nav = $('nav-list');
  nav.innerHTML = '';
  for (const mod of ADMIN_MODULES) {
    if (!canAccessModule(state.role, mod.id)) continue;
    const btn = document.createElement('button');
    btn.className = `nav-item ${state.activeModule === mod.id ? 'active' : ''}`;
    btn.textContent = mod.label;
    btn.onclick = () => {
      state.activeModule = mod.id;
      $('sidebar').classList.remove('open');
      renderNav();
      renderModule();
    };
    nav.appendChild(btn);
  }
}

function renderModule() {
  const el = $('module-view');
  const modId = state.activeModule;
  const writable = canMutate(state.role, modId);
  const s = state.snapshot;

  if (modId === 'overview') {
    el.innerHTML = `
      <div class="grid">
        <div class="stat-box"><div class="muted">Total Players</div><div class="stat-val">${s.overview.totalPlayers}</div></div>
        <div class="stat-box"><div class="muted">Published Events</div><div class="stat-val">${s.overview.publishedEvents}</div></div>
        <div class="stat-box"><div class="muted">Open Reports</div><div class="stat-val">${s.overview.openReports}</div></div>
        <div class="stat-box"><div class="muted">Config Version</div><div class="stat-val">v${s.gameConfig.configVersion || 1}</div></div>
      </div>
      <div class="card">
        <h2>Platform Status</h2>
        <p class="muted">Mode: <strong>${state.mode.toUpperCase()}</strong> | Role: <strong>${escapeHtml(state.role)}</strong> | Maintenance: <strong>${s.gameConfig.maintenanceMode ? 'ENABLED' : 'OFF'}</strong></p>
      </div>`;
    return;
  }

  if (modId === 'players') {
    el.innerHTML = `
      <div class="card">
        <h2>Player Management</h2>
        <div class="table-wrap"><table>
          <thead><tr><th>UID</th><th>Username</th><th>Level</th><th>Best Score</th><th>Status</th><th>Actions</th></tr></thead>
          <tbody>
            ${s.users.map((u) => `<tr>
              <td>${escapeHtml(u.uid)}</td>
              <td>${escapeHtml(u.username)}</td>
              <td>${u.playerLevel}</td>
              <td>${u.highestScore}</td>
              <td>${u.banned ? 'BANNED' : 'Active'}</td>
              <td class="row-actions">
                <button class="btn small secondary" data-ban="${escapeHtml(u.uid)}" data-next="${u.banned ? 'unban' : 'ban'}" ${writable ? '' : 'disabled'}>${u.banned ? 'Unban' : 'Ban'}</button>
              </td>
            </tr>`).join('')}
          </tbody>
        </table></div>
      </div>`;
    el.querySelectorAll('[data-ban]').forEach((b) => {
      b.onclick = async () => {
        if (!requireReauth()) return;
        await callBackend('moderatePlayer', { targetUid: b.dataset.ban, action: b.dataset.next });
        renderModule();
      };
    });
    return;
  }

  if (modId === 'events') {
    el.innerHTML = `
      <div class="card">
        <h2>Create & Publish Live Event (No APK Update Required)</h2>
        <form id="ev-form" class="form-grid">
          <label>Event ID <input name="eventId" required placeholder="summer_dash_2026" /></label>
          <label>Name <input name="name" required placeholder="Summer Dash" /></label>
          <label>Description <textarea name="description" rows="2" placeholder="Event details and token expiry notice"></textarea></label>
          <label>Type
            <select name="type"><option>Daily</option><option>Weekly</option><option>Monthly</option><option>Seasonal</option><option>Global Competition</option><option>Milestone</option><option>Collection</option><option>Special Promotion</option></select>
          </label>
          <label>Publication State
            <select name="publicationState"><option value="published">Published</option><option value="draft">Draft</option><option value="scheduled">Scheduled</option><option value="paused">Paused</option></select>
          </label>
          <div class="row-actions">
            <button type="button" id="ev-preview-btn" class="btn secondary">Preview Event</button>
            <button type="submit" class="btn primary" ${writable ? '' : 'disabled'}>Publish Event</button>
          </div>
        </form>
        <div id="ev-preview-box" class="card hidden" style="margin-top:12px;"></div>
      </div>
      <div class="card">
        <h2>Events (${s.events.length})</h2>
        <div class="table-wrap"><table>
          <thead><tr><th>ID</th><th>Name</th><th>Type</th><th>State</th><th>Ends</th></tr></thead>
          <tbody>${s.events.map((e) => `<tr><td>${escapeHtml(e.eventId)}</td><td>${escapeHtml(e.name)}</td><td>${escapeHtml(e.type)}</td><td>${escapeHtml(e.publicationState)}</td><td>${escapeHtml(e.endTimestamp || '')}</td></tr>`).join('')}</tbody>
        </table></div>
      </div>`;
    const form = $('ev-form');
    $('ev-preview-btn').onclick = () => {
      const fd = new FormData(form);
      const box = $('ev-preview-box');
      box.classList.remove('hidden');
      box.innerHTML = `<h3>Preview: ${escapeHtml(fd.get('name'))}</h3><p class="muted">${escapeHtml(fd.get('description'))}</p><p>State: ${escapeHtml(fd.get('publicationState'))} | Type: ${escapeHtml(fd.get('type'))}</p>`;
    };
    form.onsubmit = async (e) => {
      e.preventDefault();
      const fd = new FormData(form);
      await callBackend('publishEvent', Object.fromEntries(fd.entries()));
      renderModule();
    };
    return;
  }

  if (modId === 'shop' || modId === 'skins') {
    const items = modId === 'shop' ? s.shopCatalog : s.skins;
    el.innerHTML = `
      <div class="card">
        <h2>${modId === 'shop' ? 'Shop Catalog & Rotations' : 'Remote Skins Catalog'}</h2>
        <form id="shop-form" class="form-grid">
          <label>Item ID <input name="id" required placeholder="${modId === 'shop' ? 'util_shield_pack' : 'skin_emerald'}" /></label>
          <label>Name <input name="name" required placeholder="Item Display Name" /></label>
          <label>Currency <select name="currency"><option value="coins">Coins</option><option value="gems">Gems</option><option value="eventTokens">Event Tokens</option></select></label>
          <label>Price <input name="price" type="number" min="0" value="500" /></label>
          <button class="btn primary" type="submit" ${writable ? '' : 'disabled'}>Publish Catalog Update</button>
        </form>
      </div>
      <div class="card">
        <h3>Active Entries (${items.length})</h3>
        <div class="table-wrap"><table>
          <thead><tr><th>ID</th><th>Name</th><th>Price</th><th>Currency</th></tr></thead>
          <tbody>${items.map((i) => `<tr><td>${escapeHtml(i.id)}</td><td>${escapeHtml(i.name)}</td><td>${i.price}</td><td>${escapeHtml(i.currency)}</td></tr>`).join('')}</tbody>
        </table></div>
      </div>`;
    $('shop-form').onsubmit = async (e) => {
      e.preventDefault();
      const fd = new FormData(e.target);
      await callBackend('publishShopRotation', {
        items: [{ id: fd.get('id'), name: fd.get('name'), currency: fd.get('currency'), price: Number(fd.get('price')), category: 'Featured', available: true }]
      });
      renderModule();
    };
    return;
  }

  if (modId === 'announcements' || modId === 'notifications') {
    el.innerHTML = `
      <div class="card">
        <h2>${modId === 'announcements' ? 'Global Announcements' : 'Push Notifications (FCM)'}</h2>
        <form id="ann-form" class="form-grid">
          <label>Title <input name="title" required placeholder="Weekend Double Coins!" /></label>
          <label>Message <textarea name="body" rows="3" required placeholder="Details for players..."></textarea></label>
          <button class="btn primary" type="submit" ${writable ? '' : 'disabled'}>Send & Publish</button>
        </form>
      </div>
      <div class="card">
        <h3>Published Announcements</h3>
        ${s.announcements.map((a) => `<div class="stat-box" style="margin-bottom:8px;"><strong>${escapeHtml(a.title)}</strong><p class="muted">${escapeHtml(a.body)}</p></div>`).join('')}
      </div>`;
    $('ann-form').onsubmit = async (e) => {
      e.preventDefault();
      const fd = new FormData(e.target);
      await callBackend('sendAnnouncement', Object.fromEntries(fd.entries()));
      renderModule();
    };
    return;
  }

  if (modId === 'config' || modId === 'maintenance') {
    const c = s.gameConfig;
    el.innerHTML = `
      <div class="card">
        <h2>${modId === 'maintenance' ? 'Maintenance & Recovery Mode' : 'Remote Game Configuration'} (v${c.configVersion || 1})</h2>
        <form id="cfg-form" class="form-grid">
          <label>Base Run Speed (m/s) <input name="baseRunSpeed" type="number" step="0.5" value="${c.baseRunSpeed || 13.5}" /></label>
          <label>Max Run Speed (m/s) <input name="maxRunSpeed" type="number" step="0.5" value="${c.maxRunSpeed || 28.0}" /></label>
          <label>Interstitial Ad Frequency <input name="interstitialFrequency" type="number" min="1" value="${c.interstitialFrequency || 3}" /></label>
          <label>Maintenance Mode <select name="maintenanceMode"><option value="false" ${!c.maintenanceMode ? 'selected' : ''}>Disabled</option><option value="true" ${c.maintenanceMode ? 'selected' : ''}>Enabled</option></select></label>
          <label>Maintenance Message <input name="maintenanceMessage" value="${escapeHtml(c.maintenanceMessage || '')}" /></label>
          <button class="btn primary" type="submit" ${writable ? '' : 'disabled'}>Publish Configuration</button>
        </form>
      </div>`;
    $('cfg-form').onsubmit = async (e) => {
      e.preventDefault();
      if (!requireReauth()) return;
      const fd = new FormData(e.target);
      await callBackend('publishGameConfig', {
        baseRunSpeed: Number(fd.get('baseRunSpeed')),
        maxRunSpeed: Number(fd.get('maxRunSpeed')),
        interstitialFrequency: Number(fd.get('interstitialFrequency')),
        maintenanceMode: fd.get('maintenanceMode') === 'true',
        maintenanceMessage: fd.get('maintenanceMessage')
      });
      renderModule();
    };
    return;
  }

  if (modId === 'audit') {
    el.innerHTML = `
      <div class="card">
        <h2>Immutable Admin Audit Logs</h2>
        <div class="table-wrap"><table>
          <thead><tr><th>Time</th><th>Actor</th><th>Action</th><th>Target</th></tr></thead>
          <tbody>${s.auditLogs.map((l) => `<tr><td>${new Date(l.timestamp).toISOString()}</td><td>${escapeHtml(l.actorUid)}</td><td>${escapeHtml(l.action)}</td><td>${escapeHtml(l.target)}</td></tr>`).join('')}</tbody>
        </table></div>
      </div>`;
    return;
  }

  if (modId === 'admins') {
    el.innerHTML = `
      <div class="card">
        <h2>Admin Role Management (Super Admin Only)</h2>
        <form id="adm-form" class="form-grid">
          <label>Target Admin UID <input name="targetUid" required placeholder="uid_of_operator" /></label>
          <label>Role
            <select name="role"><option value="admin">Admin</option><option value="event_manager">Event Manager</option><option value="content_manager">Content Manager</option><option value="read_only_analyst">Read-Only Analyst</option><option value="super_admin">Super Admin</option></select>
          </label>
          <button class="btn primary" type="submit" ${writable ? '' : 'disabled'}>Assign Role</button>
        </form>
      </div>
      <div class="card">
        <h3>Configured Admins</h3>
        <div class="table-wrap"><table>
          <thead><tr><th>UID</th><th>Role</th><th>Active</th></tr></thead>
          <tbody>${s.admins.map((a) => `<tr><td>${escapeHtml(a.uid)}</td><td>${escapeHtml(a.role)}</td><td>${a.active ? 'Yes' : 'No'}</td></tr>`).join('')}</tbody>
        </table></div>
      </div>`;
    $('adm-form').onsubmit = async (e) => {
      e.preventDefault();
      if (!requireReauth()) return;
      const fd = new FormData(e.target);
      await callBackend('manageAdminRole', Object.fromEntries(fd.entries()));
      renderModule();
    };
    return;
  }

  // Remaining analytical/management modules (Missions, Rewards, Economy, Leaderboards, Seasons, Analytics)
  el.innerHTML = `
    <div class="card">
      <h2>${escapeHtml(ADMIN_MODULES.find((m) => m.id === modId)?.label || modId)}</h2>
      <p class="muted">Role: <strong>${escapeHtml(state.role)}</strong> | Write access: <strong>${writable ? 'Enabled' : 'Read-Only'}</strong></p>
      <pre style="background:#0f172a;padding:12px;border-radius:8px;overflow:auto;">${escapeHtml(JSON.stringify({
        missions: s.missions,
        reports: s.reports,
        tickets: s.tickets,
        overview: s.overview
      }, null, 2))}</pre>
    </div>`;
}

function enterDashboard(modeLabel) {
  $('auth-gate').classList.add('hidden');
  $('module-view').classList.remove('hidden');
  $('logout-btn').classList.remove('hidden');
  $('reauth-btn').classList.remove('hidden');
  $('env-badge').textContent = modeLabel;
  $('env-badge').classList.toggle('online', state.mode === 'firebase');
  $('actor-info').textContent = `${state.actorUid} (${state.role})`;
  renderNav();
  renderModule();
}

$('menu-toggle').onclick = () => $('sidebar').classList.toggle('open');
$('reauth-btn').onclick = () => requireReauth();
$('logout-btn').onclick = () => {
  state.mode = 'unconnected';
  state.idToken = '';
  $('auth-gate').classList.remove('hidden');
  $('module-view').classList.add('hidden');
  $('logout-btn').classList.add('hidden');
  $('reauth-btn').classList.add('hidden');
  $('env-badge').textContent = 'UNCONNECTED';
  $('env-badge').classList.remove('online');
  $('actor-info').textContent = 'Not signed in';
};

$('connect-btn').onclick = async () => {
  $('auth-error').textContent = '';
  state.baseUrl = $('cfg-url').value.trim();
  state.idToken = $('cfg-token').value.trim();
  if (!state.baseUrl || !state.idToken) {
    $('auth-error').textContent = 'Provide both Cloud Functions URL and Firebase Auth ID Token.';
    return;
  }
  state.mode = 'firebase';
  try {
    const snap = await callBackend('getAdminDashboardSnapshot', {});
    state.snapshot = snap;
    state.role = snap.actor?.role || 'read_only_analyst';
    state.actorUid = snap.actor?.uid || 'firebase_admin';
    state.reauthenticatedAt = Date.now();
    enterDashboard('FIREBASE LIVE');
  } catch (err) {
    state.mode = 'unconnected';
    $('auth-error').textContent = `Connection failed: ${err.message}`;
  }
};

$('sandbox-btn').onclick = () => {
  state.mode = 'sandbox';
  state.role = $('sandbox-role').value;
  state.actorUid = 'sandbox_operator';
  state.reauthenticatedAt = Date.now();
  seedSandboxSnapshot();
  enterDashboard('LOCAL QA SANDBOX');
};

fetch('runtime_config.json')
  .then((r) => (r.ok ? r.json() : null))
  .then((cfg) => {
    if (cfg && cfg.functionsBaseUrl && $('cfg-url') && !$('cfg-url').value) {
      $('cfg-url').value = cfg.functionsBaseUrl;
    }
  })
  .catch(() => {});
