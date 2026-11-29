import test from 'node:test';
import assert from 'node:assert/strict';
import { createLocalStagingServer } from '../local_server.mjs';

test('Local staging HTTP server handles end-to-end Callable requests', async () => {
  const { server } = createLocalStagingServer();
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const addr = server.address();
  const baseUrl = `http://127.0.0.1:${addr.port}`;

  const call = async (fn, data, uid = 'player_http_1') => {
    const res = await fetch(`${baseUrl}/${fn}`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        ...(uid ? { Authorization: `Bearer ${uid}` } : {})
      },
      body: JSON.stringify({ data })
    });
    return { status: res.status, json: await res.json() };
  };

  try {
    const init = await call('initPlayerProfile', {});
    assert.equal(init.status, 200);
    assert.equal(init.json.result.profile.uid, 'player_http_1');

    const sess = await call('startGameplaySession', { levelNumber: 1, gameMode: 0, levelSeed: 77 });
    assert.equal(sess.status, 200);

    const run = await call('submitGameplayResult', {
      sessionId: sess.json.result.sessionId,
      levelNumber: 1,
      gameMode: 0,
      won: true,
      score: 1400,
      distanceMeters: 220,
      coinsCollected: 25,
      durationMs: 17000,
      laneChanges: 4,
      jumps: 3,
      slides: 1
    });
    assert.equal(run.status, 200);
    assert.equal(run.json.result.wallet.coins, 152);

    const adminPub = await call('publishEvent', {
      eventId: 'http_ev_1',
      name: 'HTTP Staging Event',
      publicationState: 'published'
    }, 'staging_super_admin');
    assert.equal(adminPub.status, 200);

    const live = await call('getLiveContent', {});
    assert.equal(live.status, 200);
    assert.equal(live.json.result.events.length, 1);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
});
