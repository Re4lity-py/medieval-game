'use strict';
// Relais du jeu en ligne. Ce n'est PAS un serveur de jeu : il ne comprend rien au contenu, il se contente de faire passer
// les octets entre l'hote (qui heberge la partie sur son PC) et ses joueurs. Tout le monde se connecte EN SORTIE vers ce
// relais, donc personne n'a besoin de rediriger un port sur sa box. Pas de liste de parties : on rejoint avec un code.
//
//   hote   :  ws(s)://relais/host                 -> {"t":"hosted","code":"ABC123"}
//   joueur :  ws(s)://relais/join?code=ABC123     (ou /ABC123)
//   hote <-> relais : texte JSON {"t":"open","id":N} / {"t":"close","id":N} ; binaire = 4 octets id (uint32 BE) + donnees.
//
// Variables d'environnement : PORT (8080), HOST (0.0.0.0), MAX_SESSIONS (200), MAX_PER_SESSION (16),
//   MAX_PER_IP (20), MAX_MESSAGE (1048576), HOST_TOKEN (optionnel : si defini, l'hote doit presenter ?token=...).

const http = require('http');
const crypto = require('crypto');
const { WebSocketServer, WebSocket } = require('ws');

const cfg = {
  port: parseInt(process.env.PORT || '8080', 10),
  host: process.env.HOST || '0.0.0.0',
  maxSessions: parseInt(process.env.MAX_SESSIONS || '200', 10),
  maxPerSession: parseInt(process.env.MAX_PER_SESSION || '16', 10),
  maxPerIp: parseInt(process.env.MAX_PER_IP || '20', 10),
  maxMessage: parseInt(process.env.MAX_MESSAGE || String(1024 * 1024), 10),
  hostToken: process.env.HOST_TOKEN || '',
  maxBuffered: 4 * 1024 * 1024,
  pingMs: 20000,
  idleCloseMs: 5000,
};
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // sans 0/O/1/I
const sessions = new Map(); // code -> {host: ws, clients: Map(id -> ws), nextId}
const perIp = new Map();

function newCode() {
  for (let n = 0; n < 50; n++) {
    let c = '';
    const b = crypto.randomBytes(6);
    for (let i = 0; i < 6; i++) c += ALPHABET[b[i] % ALPHABET.length];
    if (!sessions.has(c)) return c;
  }
  return null;
}
const ipOf = (req) => (cfg.trustProxy && req.headers['x-forwarded-for'] ? String(req.headers['x-forwarded-for']).split(',')[0].trim() : req.socket.remoteAddress) || '?';
cfg.trustProxy = process.env.TRUST_PROXY === '1';
function acquireIp(ip) {
  const n = perIp.get(ip) || 0;
  if (n >= cfg.maxPerIp) return false;
  perIp.set(ip, n + 1);
  return true;
}
function releaseIp(ip) {
  const n = (perIp.get(ip) || 1) - 1;
  if (n <= 0) perIp.delete(ip); else perIp.set(ip, n);
}
const sendJson = (ws, o) => { if (ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify(o)); };

const server = http.createServer((req, res) => {
  if (req.url === '/' || req.url === '/health') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ ok: true, sessions: sessions.size }));
  } else {
    res.writeHead(404); res.end();
  }
});
const wss = new WebSocketServer({ noServer: true, maxPayload: cfg.maxMessage, perMessageDeflate: false });

server.on('upgrade', (req, socket, head) => {
  const url = new URL(req.url, 'http://x');
  const ip = ipOf(req);
  const path = url.pathname.replace(/\/+$/, '');
  const refuse = (code, msg) => { socket.write(`HTTP/1.1 ${code} ${msg}\r\nConnection: close\r\n\r\n`); socket.destroy(); };
  if (!acquireIp(ip)) return refuse(429, 'Too Many Requests');
  let role = null, code = null;
  if (path === '/host') role = 'host';
  else if (path === '/join') { role = 'join'; code = (url.searchParams.get('code') || '').toUpperCase(); }
  else if (/^\/[A-Za-z0-9]{4,12}$/.test(path)) { role = 'join'; code = path.slice(1).toUpperCase(); }
  if (!role) { releaseIp(ip); return refuse(404, 'Not Found'); }
  if (role === 'host' && cfg.hostToken && url.searchParams.get('token') !== cfg.hostToken) { releaseIp(ip); return refuse(403, 'Forbidden'); }
  if (role === 'host' && sessions.size >= cfg.maxSessions) { releaseIp(ip); return refuse(503, 'Full'); }
  if (role === 'join') {
    const s = sessions.get(code);
    if (!s) { releaseIp(ip); return refuse(404, 'Unknown code'); }
    if (s.clients.size >= cfg.maxPerSession) { releaseIp(ip); return refuse(503, 'Session full'); }
  }
  wss.handleUpgrade(req, socket, head, (ws) => {
    ws.on('close', () => releaseIp(ip));
    if (role === 'host') onHost(ws); else onJoin(ws, code);
  });
});

function keepAlive(ws) {
  ws.isAlive = true;
  ws.on('pong', () => { ws.isAlive = true; });
}

function onHost(ws) {
  keepAlive(ws);
  const code = newCode();
  if (!code) { ws.close(1013, 'no code'); return; }
  const s = { host: ws, clients: new Map(), nextId: 1 };
  sessions.set(code, s);
  sendJson(ws, { t: 'hosted', code });
  ws.on('message', (data, isBinary) => {
    if (isBinary) {                                  // hote -> joueur : 4 octets d'id + donnees
      if (data.length < 4) return;
      const c = s.clients.get(data.readUInt32BE(0));
      if (c && c.readyState === WebSocket.OPEN) {
        if (c.bufferedAmount > cfg.maxBuffered) { c.close(1008, 'slow'); return; }
        c.send(data.subarray(4), { binary: true });
      }
      return;
    }
    let m; try { m = JSON.parse(data.toString()); } catch { return; }
    if (m.t === 'close') { const c = s.clients.get(m.id); if (c) c.close(1000, 'kicked'); }
  });
  ws.on('close', () => {
    sessions.delete(code);
    for (const c of s.clients.values()) c.close(1001, 'host left');
  });
  ws.on('error', () => {});
}

function onJoin(ws, code) {
  keepAlive(ws);
  const s = sessions.get(code);
  if (!s) { ws.close(1008, 'unknown'); return; }
  const id = s.nextId++;
  s.clients.set(id, ws);
  sendJson(s.host, { t: 'open', id });
  ws.on('message', (data, isBinary) => {             // joueur -> hote
    if (!isBinary || s.host.readyState !== WebSocket.OPEN) return;
    if (s.host.bufferedAmount > cfg.maxBuffered) { s.host.close(1008, 'slow host'); return; }
    const head = Buffer.alloc(4); head.writeUInt32BE(id, 0);
    s.host.send(Buffer.concat([head, data]), { binary: true });
  });
  ws.on('close', () => {
    s.clients.delete(id);
    sendJson(s.host, { t: 'close', id });
  });
  ws.on('error', () => {});
}

const timer = setInterval(() => {
  for (const ws of wss.clients) {
    if (ws.isAlive === false) { ws.terminate(); continue; }
    ws.isAlive = false;
    try { ws.ping(); } catch { /* ignore */ }
  }
}, cfg.pingMs);
timer.unref();

function start(port = cfg.port, host = cfg.host) {
  return new Promise((resolve) => server.listen(port, host, () => resolve(server)));
}
function stop() {
  clearInterval(timer);
  for (const ws of wss.clients) ws.terminate();
  return new Promise((resolve) => server.close(resolve));
}
module.exports = { start, stop, sessions, cfg };

if (require.main === module) {
  start().then(() => console.log(`Relais pret sur ${cfg.host}:${cfg.port} (sessions max ${cfg.maxSessions}, ${cfg.maxPerSession} joueurs/session)`));
  const bye = () => { stop().then(() => process.exit(0)); };
  process.on('SIGINT', bye); process.on('SIGTERM', bye);
}
