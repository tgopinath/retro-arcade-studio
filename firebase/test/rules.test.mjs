// Realtime Database rules tests for Retro Arcade's block (ra_*), run on the
// emulator against the stand-in shared rules + our block:
//   sh tools/rules/test-rules.sh
// Plain node:test + fetch, no npm packages.
import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';

const HOST = process.env.FIREBASE_DATABASE_EMULATOR_HOST || '127.0.0.1:9300';
const NS = 'demo-retro-arcade-default-rtdb';
const SV = { '.sv': 'timestamp' };

function token(uid) {
  const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  return b64({ alg: 'none', typ: 'JWT' }) + '.' + b64({
    sub: uid, user_id: uid, iat: now, exp: now + 3600, aud: 'demo-retro-arcade',
    iss: 'https://securetoken.google.com/demo-retro-arcade', firebase: { sign_in_provider: 'anonymous', identities: {} },
  }) + '.';
}

async function call(who, method, path, body) {
  const url = `http://${HOST}/${path}.json?ns=${NS}` + (who && who !== 'owner' ? `&auth=${token(who)}` : '');
  const headers = { 'Content-Type': 'application/json' };
  if (who === 'owner') headers.Authorization = 'Bearer owner';
  const r = await fetch(url, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  const text = await r.text();
  return { status: r.status, body: text ? JSON.parse(text) : null };
}
const ok = async (p) => { const r = await p; assert.equal(r.status, 200, JSON.stringify(r.body)); return r.body; };
const denied = async (p) => { const r = await p; assert.notEqual(r.status, 200, 'expected the rules to refuse this'); };
const sleep = (ms) => new Promise((res) => setTimeout(res, ms));

const CODE = 'ABCDEF';
const R = `ra_rooms/${CODE}`;
const H = 'hostUid1';
const G = 'guestUid2';
const T3 = 'thirdUid3';
const X = 'strangerUid9';
const nk = { a: 3, b: 7 };

function newRoom(meta = {}) {
  return {
    meta: { game: 'snake_evolution', host: H, max: 4, seed: 4242, opt: 0, pub: true, created: SV, expires: Date.now() + 7200000, ...meta },
    slots: { 0: H },
    players: { [H]: { slot: 0, nk, seen: SV } },
    state: { phase: 'lobby' },
  };
}
const joinUpd = (uid, slot) => ({ [`slots/${slot}`]: uid, [`players/${uid}`]: { slot, nk, seen: SV } });

async function playing(meta = {}) {
  await ok(call(H, 'PUT', R, newRoom(meta)));
  await ok(call(G, 'PATCH', R, joinUpd(G, 1)));
  await ok(call(H, 'PATCH', `${R}/state`, { phase: 'play', startAt: SV }));
}

beforeEach(async () => {
  await ok(call('owner', 'PUT', '', null));
});

// ---------------------------------------------------------------- rooms

test('signed-out visitors can do nothing', async () => {
  await denied(call(null, 'PUT', R, newRoom()));
  await ok(call(H, 'PUT', R, newRoom()));
  await denied(call(null, 'GET', `${R}/meta`));
  await denied(call(null, 'GET', R));
  await denied(call(null, 'GET', `ra_open/snake_evolution`));
});

test('a guest creates a room as its host; bad rooms are refused', async () => {
  await ok(call(H, 'PUT', R, newRoom()));
  await ok(call('owner', 'PUT', '', null));
  await denied(call(H, 'PUT', R, newRoom({ host: G })));                     // host must be me
  await denied(call(H, 'PUT', 'ra_rooms/ABCDE1', newRoom()));               // bad code
  await denied(call(H, 'PUT', 'ra_rooms/ABCDEI', newRoom()));               // no I or O in codes
  await denied(call(H, 'PUT', R, newRoom({ game: 'chess' })));              // unknown game
  await denied(call(H, 'PUT', R, newRoom({ game: 'snake_evolution', max: 7 }))); // snake: 2..6
  await denied(call(H, 'PUT', R, newRoom({ game: 'tank_battle', max: 3 })));     // tank: 1v1 or 2v2
  await denied(call(H, 'PUT', R, newRoom({ game: 'bomb_maze', max: 5 })));       // bomb: 2..4
  await denied(call(H, 'PUT', R, newRoom({ game: 'retro_highway', max: 4 })));   // highway: 1v1
  await denied(call(H, 'PUT', R, newRoom({ game: 'snake_evolution', opt: 1 })));  // teams only for tanks
  await ok(call(H, 'PUT', R, newRoom({ game: 'tank_battle', max: 4, opt: 1 })));
  await ok(call('owner', 'PUT', '', null));
  await denied(call(H, 'PUT', R, newRoom({ expires: Date.now() + 99 * 3600000 }))); // expiry at most 3 h
  const pre = newRoom();
  pre.slots[1] = G;                                                          // can't pre-fill seats
  await denied(call(H, 'PUT', R, pre));
  const st = newRoom();
  st.state = { phase: 'play', startAt: SV };                                 // must start in the lobby
  await denied(call(H, 'PUT', R, st));
  const sn = newRoom();
  sn.snap = { t: 1, s: 'x', at: SV };
  await denied(call(H, 'PUT', R, sn));
});

test('a live room cannot be overwritten; an expired one can be reused', async () => {
  await ok(call(H, 'PUT', R, newRoom()));
  await denied(call(X, 'PUT', R, { ...newRoom(), meta: { ...newRoom().meta, host: X }, slots: { 0: X }, players: { [X]: { slot: 0, nk, seen: SV } } }));
  await ok(call('owner', 'PUT', `${R}/meta/expires`, Date.now() - 1000));
  await ok(call(X, 'PUT', R, { ...newRoom(), meta: { ...newRoom().meta, host: X }, slots: { 0: X }, players: { [X]: { slot: 0, nk, seen: SV } } }));
});

test('meta, slots and state are readable to check a code; the rest is members only', async () => {
  await ok(call(H, 'PUT', R, newRoom()));
  await ok(call(X, 'GET', `${R}/meta`));
  await ok(call(X, 'GET', `${R}/slots`));
  await ok(call(X, 'GET', `${R}/state`));
  await denied(call(X, 'GET', R));
  await denied(call(X, 'GET', `${R}/players`));
  await ok(call(H, 'GET', R));
  await ok(call(G, 'PATCH', R, joinUpd(G, 1)));
  await ok(call(G, 'GET', R));
});

test('joining takes one free seat below the room size', async () => {
  await ok(call(H, 'PUT', R, newRoom({ max: 2 })));
  await denied(call(G, 'PATCH', R, joinUpd(G, 0)));          // the host's seat
  await denied(call(G, 'PATCH', R, joinUpd(G, 2)));          // above max
  await denied(call(G, 'PATCH', R, { 'slots/1': G }));        // seat without a player entry
  await denied(call(G, 'PATCH', R, { 'slots/1': X, [`players/${X}`]: { slot: 1, nk, seen: SV } })); // for someone else
  await ok(call(G, 'PATCH', R, joinUpd(G, 1)));
  await denied(call(T3, 'PATCH', R, joinUpd(T3, 1)));        // taken
  await denied(call(G, 'PATCH', R, joinUpd(G, 1)));          // twice
  await denied(call(G, 'PUT', `${R}/players/${G}/slot`, 0));  // can't change seat
  await ok(call(G, 'PUT', `${R}/players/${G}/seen`, SV));
  await ok(call(G, 'PUT', `${R}/players/${G}/left`, true));
  await denied(call(G, 'PUT', `${R}/players/${H}/left`, true)); // only my own entry
  await denied(call(G, 'PUT', `${R}/players/${G}/nk/a`, 31));   // nickname words only
  await denied(call(G, 'PUT', `${R}/players/${G}/name`, 'Bob')); // no free text anywhere
});

test('six snakes fit; a seventh does not', async () => {
  await ok(call(H, 'PUT', R, newRoom({ max: 6 })));
  for (let i = 1; i <= 5; i++) await ok(call('u' + i, 'PATCH', R, joinUpd('u' + i, i)));
  await denied(call('u6', 'PATCH', R, joinUpd('u6', 6)));
});

test('no joining once the match started', async () => {
  await playing();
  await denied(call(T3, 'PATCH', R, joinUpd(T3, 2)));
});

test('only the host writes state: start, finish with a result, never back', async () => {
  await ok(call(H, 'PUT', R, newRoom()));
  await ok(call(G, 'PATCH', R, joinUpd(G, 1)));
  await denied(call(G, 'PATCH', `${R}/state`, { phase: 'play', startAt: SV }));
  await denied(call(H, 'PATCH', `${R}/state`, { phase: 'play' }));             // needs startAt
  await denied(call(H, 'PATCH', `${R}/state`, { phase: 'play', startAt: 5 }));  // server time only
  await ok(call(H, 'PATCH', `${R}/state`, { phase: 'play', startAt: SV }));
  await denied(call(H, 'PATCH', `${R}/state`, { phase: 'lobby' }));
  await denied(call(H, 'PATCH', `${R}/state`, { res: { w: H, r: 'win', s: '' } })); // result only when done
  await denied(call(G, 'PATCH', `${R}/state`, { phase: 'done', res: { w: G, r: 'win', s: '' } }));
  await ok(call(H, 'PATCH', `${R}/state`, { phase: 'done', res: { w: H, r: 'win', s: `${H}:5,${G}:2` } }));
  await denied(call(H, 'PATCH', `${R}/state`, { phase: 'play' }));
  await denied(call(H, 'PATCH', `${R}/state`, { res: { w: G, r: 'win', s: '' } })); // result written once
});

test('snapshots: host only, while playing, tick grows, at most every 40 ms', async () => {
  await ok(call(H, 'PUT', R, newRoom()));
  await ok(call(G, 'PATCH', R, joinUpd(G, 1)));
  await denied(call(H, 'PUT', `${R}/snap`, { t: 1, s: 'AAAA', at: SV }));  // not started
  await ok(call(H, 'PATCH', `${R}/state`, { phase: 'play', startAt: SV }));
  await denied(call(G, 'PUT', `${R}/snap`, { t: 1, s: 'AAAA', at: SV }));  // guests can't
  await ok(call(H, 'PUT', `${R}/snap`, { t: 1, s: 'AAAA', at: SV }));
  await denied(call(H, 'PUT', `${R}/snap`, { t: 2, s: 'AAAA', at: SV }));  // too soon
  await sleep(60);
  await denied(call(H, 'PUT', `${R}/snap`, { t: 1, s: 'AAAA', at: SV }));  // same tick
  await denied(call(H, 'PUT', `${R}/snap`, { t: 3, s: 'A'.repeat(1601), at: SV })); // too big
  await denied(call(H, 'PUT', `${R}/snap`, { t: 3, s: 'AAAA', at: 5 }));   // server time only
  await ok(call(H, 'PUT', `${R}/snap`, { t: 3, s: 'AAAA', at: SV }));
  await ok(call(H, 'PATCH', `${R}/state`, { phase: 'done', res: { w: H, r: 'win', s: '' } }));
  await sleep(60);
  await denied(call(H, 'PUT', `${R}/snap`, { t: 4, s: 'AAAA', at: SV }));  // over
});

test('inputs: only my own slot, sequence grows, rate-limited, small', async () => {
  await playing();
  await ok(call(G, 'PUT', `${R}/in/${G}`, { q: 10, i: '2,0', at: SV }));
  await denied(call(H, 'PUT', `${R}/in/${G}`, { q: 11, i: '2,0', at: SV })); // someone else's slot
  await denied(call(X, 'PUT', `${R}/in/${X}`, { q: 1, i: '2,0', at: SV }));  // not a member
  await sleep(50);
  await denied(call(G, 'PUT', `${R}/in/${G}`, { q: 10, i: '3,0', at: SV })); // same sequence
  await denied(call(G, 'PUT', `${R}/in/${G}`, { q: 9, i: '3,0', at: SV }));  // older
  await denied(call(G, 'PUT', `${R}/in/${G}`, { q: 11, i: 'x'.repeat(65), at: SV }));
  await ok(call(G, 'PUT', `${R}/in/${G}`, { q: 11, i: '3,0', at: SV }));
  await denied(call(G, 'PUT', `${R}/in/${G}`, { q: 12, i: '1,0', at: SV })); // too fast
  await ok(call(G, 'PUT', `${R}/players/${G}/left`, true));
  await sleep(50);
  await denied(call(G, 'PUT', `${R}/in/${G}`, { q: 13, i: '1,0', at: SV })); // left the match
});

test('emotes: fixed faces, my own, one every 1.5 s', async () => {
  await ok(call(H, 'PUT', R, newRoom()));
  await ok(call(H, 'PUT', `${R}/emo/${H}`, { e: 2, at: SV }));
  await denied(call(H, 'PUT', `${R}/emo/${H}`, { e: 1, at: SV }));          // too soon
  await denied(call(X, 'PUT', `${R}/emo/${X}`, { e: 1, at: SV }));          // not a member
  await ok(call(G, 'PATCH', R, joinUpd(G, 1)));
  await denied(call(G, 'PUT', `${R}/emo/${G}`, { e: 6, at: SV }));          // fixed set only
  await denied(call(G, 'PUT', `${R}/emo/${G}`, { e: 1, at: SV, text: 'hi' })); // no text
  await denied(call(G, 'PUT', `${R}/emo/${H}`, { e: 1, at: SV }));          // not someone else's
  await ok(call(G, 'PUT', `${R}/emo/${G}`, { e: 1, at: SV }));
});

test('race finishes: once, my own, server time, race games only', async () => {
  await playing({ game: 'retro_highway', max: 2 });
  await denied(call(G, 'PUT', `${R}/fin/${G}`, 12345));
  await ok(call(G, 'PUT', `${R}/fin/${G}`, SV));
  await denied(call(G, 'PUT', `${R}/fin/${G}`, SV));
  await denied(call(G, 'PUT', `${R}/fin/${H}`, SV));
  await ok(call('owner', 'PUT', '', null));
  await playing({ game: 'snake_evolution' });
  await denied(call(G, 'PUT', `${R}/fin/${G}`, SV));
});

test('rematch pointer is set once by a member', async () => {
  await playing();
  await denied(call(X, 'PUT', `${R}/next`, 'BCDEFG'));
  await denied(call(G, 'PUT', `${R}/next`, CODE));
  await ok(call(G, 'PUT', `${R}/next`, 'BCDEFG'));
  await denied(call(H, 'PUT', `${R}/next`, 'CDEFGH'));
});

// ---------------------------------------------------------------- quick match

test('quick-match entries: by the room host, fresh, of the right game', async () => {
  await ok(call(H, 'PUT', R, newRoom()));
  const e = { n: 1, max: 4, nk, at: SV };
  await denied(call(G, 'PUT', `ra_open/snake_evolution/${CODE}`, e));     // not the host
  await denied(call(H, 'PUT', `ra_open/tank_battle/${CODE}`, e));         // wrong game
  await denied(call(H, 'PUT', `ra_open/snake_evolution/${CODE}`, { ...e, max: 6 })); // must match the room
  await ok(call(H, 'PUT', `ra_open/snake_evolution/${CODE}`, e));
  await ok(call(X, 'GET', 'ra_open/snake_evolution'));
  await denied(call(H, 'PUT', `ra_open/snake_evolution/${CODE}`, { ...e, n: 2 })); // too soon
  await denied(call(X, 'DELETE', `ra_open/snake_evolution/${CODE}`));     // not stale yet
  await ok(call(H, 'DELETE', `ra_open/snake_evolution/${CODE}`));
  await ok(call('owner', 'PUT', `ra_open/snake_evolution/${CODE}`, { ...e, at: Date.now() - 200000 }));
  await ok(call(X, 'DELETE', `ra_open/snake_evolution/${CODE}`));         // stale: anyone may clear
});

// ---------------------------------------------------------------- invites, clock

test('invites: from a lobby member to a friend; only the owner reads', async () => {
  await ok(call(H, 'PUT', R, newRoom()));
  const inv = { code: CODE, game: 'snake_evolution', nk, at: SV };
  await ok(call(H, 'PUT', `ra_inbox/${G}/${H}`, inv));
  await denied(call(X, 'PUT', `ra_inbox/${G}/${X}`, inv));                 // not in that room
  await denied(call(H, 'PUT', `ra_inbox/${G}/${X}`, inv));                 // as someone else
  await denied(call(H, 'PUT', `ra_inbox/${G}/${H}`, { ...inv, game: 'tank_battle' }));
  await denied(call(H, 'PUT', `ra_inbox/${G}/${H}`, { ...inv, msg: 'hi' })); // no text
  await ok(call(G, 'GET', `ra_inbox/${G}`));
  await denied(call(H, 'GET', `ra_inbox/${G}`));
  await ok(call(G, 'DELETE', `ra_inbox/${G}/${H}`));
});

test('clock: my own spot, server time only', async () => {
  const t = await ok(call(G, 'PUT', `ra_clock/${G}`, SV));
  assert.ok(Math.abs(t - Date.now()) < 60000);
  await denied(call(G, 'PUT', `ra_clock/${G}`, 5));
  await denied(call(G, 'PUT', `ra_clock/${H}`, SV));
  await denied(call(H, 'GET', `ra_clock/${G}`));
});

// ---------------------------------------------------------------- crews

const CR = 'ra_crews/bomb_maze/CLANAB';
const newCrew = (uid = H, game = 'bomb_maze', max = 8) => ({ nm: { a: 1, b: 2 }, owner: uid, max, created: SV, seats: { 0: uid }, members: { [uid]: { nk, seat: 0 } } });
const crewJoin = (uid, seat) => ({ [`seats/${seat}`]: uid, [`members/${uid}`]: { nk, seat } });

test('crews: made by their owner with one seat; names are word indexes', async () => {
  await denied(call(H, 'PUT', 'ra_crews/snake_evolution/CLANAB', newCrew()));  // games with crews only
  await denied(call(H, 'PUT', CR, newCrew(G)));                                  // as someone else
  await denied(call(H, 'PUT', CR, { ...newCrew(), max: 20 }));                   // clans have 8 seats
  await denied(call(H, 'PUT', CR, { ...newCrew(), nm: { a: 1, b: 2, text: 'x' } }));
  await denied(call(H, 'PUT', CR, { ...newCrew(), seats: { 0: H, 1: G }, members: { [H]: { nk, seat: 0 }, [G]: { nk, seat: 1 } } }));
  await ok(call(H, 'PUT', CR, newCrew()));
  await denied(call(G, 'PUT', CR, newCrew(G)));                                  // taken
  await ok(call(H, 'PUT', 'ra_crews/block_master/TEAMAB', newCrew(H, 'block_master', 10)));
  await ok(call(X, 'GET', 'ra_crews/bomb_maze'));
});

test('crews: join a free seat, leave cleanly, 8 seats in a clan', async () => {
  await ok(call(H, 'PUT', CR, newCrew()));
  await ok(call(G, 'PATCH', CR, crewJoin(G, 1)));
  await denied(call(T3, 'PATCH', CR, crewJoin(T3, 1)));          // taken
  await denied(call(G, 'PATCH', CR, crewJoin(G, 2)));            // already a member
  await denied(call(T3, 'PATCH', CR, crewJoin(T3, 8)));          // clans: seats 0..7
  await denied(call(G, 'PATCH', CR, { [`members/${G}`]: null })); // leaving needs the seat freed too
  await ok(call(G, 'PATCH', CR, { 'seats/1': null, [`members/${G}`]: null }));
  await ok(call(T3, 'PATCH', CR, crewJoin(T3, 1)));
  await denied(call(T3, 'PATCH', CR, { 'nm/a': 5 }));            // the name stays
  await denied(call(G, 'PATCH', CR, { [`members/${T3}`]: null, 'seats/1': null })); // not someone else
  await ok(call(H, 'PUT', 'ra_crews/block_master/TEAMAB', newCrew(H, 'block_master', 10)));
  await ok(call(G, 'PATCH', 'ra_crews/block_master/TEAMAB', crewJoin(G, 9)));        // teams: 10 seats
});

test('crew points: own entry, members only, small steps, never down', async () => {
  await ok(call(H, 'PUT', CR, newCrew()));
  const P = (uid, wk = '2026-W53') => `ra_crewpts/bomb_maze/${wk}/CLANAB/${uid}`;
  await denied(call(G, 'PUT', P(G), { p: 4, at: SV }));           // not a member
  await ok(call(H, 'PUT', P(H), { p: 4, at: SV }));
  await denied(call(H, 'PUT', P(G), { p: 4, at: SV }));           // someone else's
  await denied(call(H, 'PUT', P(H, 'week-1'), { p: 1, at: SV }));  // week keys only
  await denied(call(H, 'PUT', P(H), { p: 6, at: SV }));           // too soon
  await sleep(5100);
  await denied(call(H, 'PUT', P(H), { p: 10, at: SV }));          // step over 5
  await denied(call(H, 'PUT', P(H), { p: 3, at: SV }));           // never down
  await ok(call(H, 'PUT', P(H), { p: 9, at: SV }));
  await ok(call(X, 'GET', 'ra_crewpts/bomb_maze/2026-W53'));       // the clan board is public
  await ok(call(H, 'PUT', 'ra_crews/block_master/TEAMAB', newCrew(H, 'block_master', 10)));
  await ok(call(H, 'PUT', 'ra_crewpts/block_master/2026-W53/TEAMAB/' + H, { p: 400, at: SV })); // team lines: 400 a step
  await denied(call(H, 'PUT', 'ra_crewpts/block_master/2026-W52/TEAMAB/' + H, { p: 401, at: SV }));
});

test('nothing outside the block is touched, other apps keep their rules', async () => {
  await denied(call(H, 'PUT', 'ra_other/x', 1));
  await ok(call(H, 'PUT', 'otherApp/x', { owner: H }));
  await denied(call(H, 'PUT', 'anotherApp/x', 1));
});
