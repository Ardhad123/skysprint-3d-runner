import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { ADMIN_MODULES, canAccessModule, canMutate } from '../rbac.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const dashboardRoot = path.resolve(__dirname, '..');

test('All 17 admin modules are registered with valid RBAC permissions', () => {
  assert.equal(ADMIN_MODULES.length, 17);
  assert.equal(canAccessModule('super_admin', 'admins'), true);
  assert.equal(canAccessModule('admin', 'admins'), false);
  assert.equal(canMutate('read_only_analyst', 'events'), false);
  assert.equal(canMutate('event_manager', 'events'), true);
  assert.equal(canMutate('event_manager', 'config'), false);
  assert.equal(canMutate('content_manager', 'shop'), true);
  assert.equal(canMutate('content_manager', 'admins'), false);
});

test('No service account keys or OAuth secrets appear in admin dashboard source', () => {
  const files = ['index.html', 'app.js', 'rbac.js', 'styles.css'];
  for (const f of files) {
    const content = fs.readFileSync(path.join(dashboardRoot, f), 'utf8');
    assert.equal(content.includes('PRIVATE KEY'), false, `Private key leak in ${f}`);
    assert.equal(content.includes('service_account'), false, `Service account reference in ${f}`);
  }
});
