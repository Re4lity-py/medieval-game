'use strict';
// Test du relais seul (protocole hote / joueurs). Lancer : npm test
process.env.MAX_PER_SESSION = '2';
const { WebSocket } = require('ws');
const relay = require('./relay');

let fails = 0;
const ok = (c, m) => { console.log((c ? '  ok   ' : '  FAIL ') + m); if (!c) fails++; };
const open = (url) => new Promise((res, rej) => {
  const w = new WebSocket(url);
  w.queue = []; w.waiters = [];
  w.on('message', (d, b) => { const m = { d, b }; const f = w.waiters.shift(); if (f) f(m); else w.queue.push(m); });
  w.once('open', () => res(w));
  w.once('error', rej);
  w.once('unexpected-response', (_q, r) => rej(new Error('HTTP ' + r.statusCode)));
});
const next = (w) => new Promise((res) => { const m = w.queue.shift(); if (m) res(m); else w.waiters.push(res); });
const closed = (w) => new Promise((res) => w.once('close', (c) => res(c)));
const status = (p) => p.then(() => 'open', (e) => e.message);

(async () => {
  const server = await relay.start(0, '127.0.0.1');
  const base = `ws://127.0.0.1:${server.address().port}`;

  const host = await open(`${base}/host`);
  const hosted = JSON.parse((await next(host)).d.toString());
  ok(hosted.t === 'hosted' && /^[A-HJ-NP-Z2-9]{6}$/.test(hosted.code), `l'hôte reçoit un code (${hosted.code})`);
  const code = hosted.code;

  // joueur 1 : /join?code=
  let p = next(host);
  const c1 = await open(`${base}/join?code=${code.toLowerCase()}`);
  let m = await p;
  ok(!m.b && JSON.parse(m.d.toString()).t === 'open' && JSON.parse(m.d.toString()).id === 1, 'l\'hôte est prévenu de l\'arrivée du joueur 1 (code insensible à la casse)');

  // joueur -> hôte : id + données
  p = next(host);
  c1.send(Buffer.from([9, 8, 7]), { binary: true });
  m = await p;
  ok(m.b && m.d.readUInt32BE(0) === 1 && m.d.subarray(4).equals(Buffer.from([9, 8, 7])), 'joueur -> hôte : 4 octets d\'id + données intactes');

  // hôte -> joueur
  p = next(c1);
  host.send(Buffer.concat([Buffer.from([0, 0, 0, 1]), Buffer.from([1, 2, 3, 4])]), { binary: true });
  m = await p;
  ok(m.b && m.d.equals(Buffer.from([1, 2, 3, 4])), 'hôte -> joueur : données intactes, sans l\'id');

  // joueur 2 par /CODE ; isolation entre joueurs
  p = next(host);
  const c2 = await open(`${base}/${code}`);
  m = await p;
  ok(JSON.parse(m.d.toString()).id === 2, 'joueur 2 par /CODE reçoit l\'id 2');
  let leaked = false;
  c1.on('message', () => { leaked = true; });
  host.send(Buffer.concat([Buffer.from([0, 0, 0, 2]), Buffer.from([5])]), { binary: true });
  const got2 = await next(c2);
  await new Promise((r) => setTimeout(r, 150));
  ok(got2.d.equals(Buffer.from([5])) && !leaked, 'un message pour le joueur 2 n\'arrive pas au joueur 1');

  // refus
  ok((await status(open(`${base}/join?code=ZZZZZZ`))) === 'HTTP 404', 'code inconnu -> 404');
  ok((await status(open(`${base}/n-importe-quoi`))) === 'HTTP 404', 'chemin inconnu -> 404');
  ok((await status(open(`${base}/${code}`))) === 'HTTP 503', 'session pleine (2 joueurs max ici) -> 503');

  // l'hôte expulse un joueur
  p = closed(c1);
  host.send(JSON.stringify({ t: 'close', id: 1 }));
  await p;
  ok(true, 'l\'hôte peut expulser un joueur');
  m = await next(host);
  ok(JSON.parse(m.d.toString()).t === 'close' && JSON.parse(m.d.toString()).id === 1, 'l\'hôte est prévenu du départ');

  // l'hôte part : les joueurs sont déconnectés, le code disparaît
  p = closed(c2);
  host.close();
  await p;
  ok(true, 'quand l\'hôte part, les joueurs sont déconnectés');
  await new Promise((r) => setTimeout(r, 100));
  ok(relay.sessions.size === 0, 'la session est supprimée');
  ok((await status(open(`${base}/join?code=${code}`))) === 'HTTP 404', 'l\'ancien code ne marche plus');

  const health = await fetch(`http://127.0.0.1:${server.address().port}/health`).then((r) => r.json());
  ok(health.ok === true, '/health répond (pour les hébergeurs)');

  await relay.stop();
  console.log('RESULTAT :', fails === 0 ? 'PASS' : `ECHEC (${fails})`);
  process.exit(fails ? 1 : 0);
})().catch((e) => { console.error('ERREUR', e); process.exit(1); });
