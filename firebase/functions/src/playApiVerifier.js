import crypto from 'node:crypto';
import fs from 'node:fs';

function base64Url(input) {
  return Buffer.from(input).toString('base64url');
}

function loadServiceAccount() {
  const inline = process.env.PLAY_DEVELOPER_API_SA_JSON;
  if (inline && inline.trim().startsWith('{')) {
    return JSON.parse(inline);
  }
  const saPath = process.env.GOOGLE_PLAY_SA_PATH || process.env.GOOGLE_APPLICATION_CREDENTIALS;
  if (saPath && fs.existsSync(saPath)) {
    return JSON.parse(fs.readFileSync(saPath, 'utf8'));
  }
  return null;
}

async function fetchGoogleAccessToken(sa) {
  const now = Math.floor(Date.now() / 1000);
  const header = base64Url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claim = base64Url(JSON.stringify({
    iss: sa.client_email,
    scope: 'https://www.googleapis.com/auth/androidpublisher',
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600
  }));
  const unsigned = `${header}.${claim}`;
  const signature = crypto.createSign('RSA-SHA256').update(unsigned).sign(sa.private_key, 'base64url');
  const assertion = `${unsigned}.${signature}`;

  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion
    })
  });
  if (!res.ok) {
    throw new Error(`Google OAuth token exchange failed: HTTP ${res.status}`);
  }
  const json = await res.json();
  return json.access_token;
}

/**
 * Creates a Google Play Developer API v3 purchase verifier when service-account credentials
 * are available via environment/Secret Manager. Returns null if unconfigured (failing closed).
 */
export function createPlayApiVerifier(packageName) {
  const pkg = packageName || process.env.GOOGLE_PLAY_PACKAGE_NAME;
  if (!pkg) return null;

  return async ({ productId, purchaseToken }) => {
    const sa = loadServiceAccount();
    if (!sa) {
      throw new Error('Google Play service account credentials not configured (PLAY_DEVELOPER_API_SA_JSON / GOOGLE_APPLICATION_CREDENTIALS).');
    }
    const accessToken = await fetchGoogleAccessToken(sa);
    const url = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${encodeURIComponent(pkg)}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}`;
    const res = await fetch(url, {
      headers: { Authorization: `Bearer ${accessToken}` }
    });
    if (!res.ok) {
      return { purchaseState: -1, httpStatus: res.status };
    }
    return await res.json();
  };
}
