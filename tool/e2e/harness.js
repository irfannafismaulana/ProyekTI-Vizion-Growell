// Bantuan CDP untuk menguji aplikasi Flutter web lewat pohon semantics (Chrome headless).
const { spawn } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');
const http = require('http');

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const getJson = (u) => new Promise((res, rej) => http.get(u, (r) => { let d = ''; r.on('data', (c) => (d += c)); r.on('end', () => { try { res(JSON.parse(d)); } catch (e) { rej(e); } }); }).on('error', rej));
const CHROME = process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe';

async function launch(port) {
  const prof = fs.mkdtempSync(path.join(os.tmpdir(), 'growell-e2e-'));
  const chrome = spawn(CHROME, ['--headless=new', `--remote-debugging-port=${port}`, `--user-data-dir=${prof}`, '--no-first-run', 'about:blank'], { stdio: 'ignore' });
  let ver;
  for (let i = 0; i < 150 && !ver; i++) { try { ver = await getJson(`http://127.0.0.1:${port}/json/version`); } catch { await sleep(200); } }
  const ws = new WebSocket(ver.webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r));
  let id = 0;
  const cb = new Map();
  const listeners = [];
  ws.onmessage = (m) => {
    const j = JSON.parse(m.data);
    if (j.id && cb.has(j.id)) { cb.get(j.id)(j); cb.delete(j.id); return; }
    for (const l of listeners) l(j);
  };
  const send = (method, params = {}, sessionId) => new Promise((res, rej) => {
    const i = ++id;
    cb.set(i, (j) => (j.error ? rej(new Error(method + ' ' + j.error.message)) : res(j.result)));
    ws.send(JSON.stringify({ id: i, method, params, sessionId }));
  });
  const close = () => {
    ws.close();
    chrome.kill();
    setTimeout(() => { try { fs.rmSync(prof, { recursive: true, force: true }); } catch { /* Chrome masih menutup berkas */ } }, 1500);
  };
  return { chrome, ws, send, listeners, close };
}

const SEM_TEXT = "((e.getAttribute('aria-label')||'') + ' ' + [...e.childNodes].filter(n=>n.nodeType===3).map(n=>n.textContent).join(' ')).trim()";
const INNER_INPUT = "e.querySelector('input,textarea') && ![...e.querySelectorAll('flt-semantics')].some(c => c.querySelector('input,textarea'))";

/// Satu tab terisolasi (konteks browser sendiri = sesi login sendiri).
async function newPage(b, { width = 412, height = 1300 } = {}) {
  const { browserContextId } = await b.send('Target.createBrowserContext');
  const { targetId } = await b.send('Target.createTarget', { url: 'about:blank', browserContextId });
  const sid = (await b.send('Target.attachToTarget', { targetId, flatten: true })).sessionId;
  const s = (m, p) => b.send(m, p, sid);
  const errors = [];
  b.listeners.push((j) => {
    if (j.sessionId !== sid) return;
    if (j.method === 'Runtime.exceptionThrown') {
      const d = j.params.exceptionDetails;
      errors.push('EXCEPTION ' + ((d.exception && d.exception.description) || d.text).split('\n').slice(0, 5).join(' <- ').slice(0, 700));
    }
    if (j.method === 'Runtime.consoleAPICalled') {
      const txt = j.params.args.map((a) => a.value ?? a.description ?? '').join(' ');
      if (j.params.type === 'error' || /EXCEPTION CAUGHT|Another exception|overflowed|Unhandled|Exception:|TypeError|Null check/i.test(txt)) {
        errors.push(`console.${j.params.type} ` + txt.split('\n').slice(0, 3).join(' | ').slice(0, 400));
      }
    }
  });
  await s('Page.enable');
  await s('Runtime.enable');
  await s('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false });
  const ev = async (e) => (await s('Runtime.evaluate', { expression: e, returnByValue: true, awaitPromise: true })).result.value;
  const enableSem = () => ev(`(() => { const p = document.querySelector('flt-semantics-placeholder'); if (p) p.click(); return true; })()`);
  const texts = async () => {
    await enableSem();
    return ev(`[...document.querySelectorAll('flt-semantics')].map(e => ${SEM_TEXT}).filter(Boolean)`);
  };
  /// Teks lengkap (termasuk elemen bersarang) untuk pencarian.
  const allText = async () => {
    await enableSem();
    return ev("[...document.querySelectorAll('flt-semantics')].map(e => (e.getAttribute('aria-label')||'') + ' ' + e.textContent).join('|~|')");
  };
  const has = async (re) => (await texts()).some((t) => re.test(t)) || (await allText()).split('|~|').some((t) => re.test(t.trim()));
  async function waitFor(re, ms = 20000) {
    const end = Date.now() + ms;
    while (Date.now() < end) { if (await has(re)) return true; await sleep(250); }
    return false;
  }
  async function tapAt(x, y) {
    for (const type of ['mousePressed', 'mouseReleased']) await s('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1 });
  }
  /// Klik node semantics yang label/teksnya cocok (indeks ke-n). opt.left: klik dekat sisi kiri.
  async function click(re, n = 0, opt = {}) {
    await enableSem();
    const rect = await ev(`(() => {
      const re = new RegExp(${JSON.stringify(re.source)}, ${JSON.stringify(re.flags)});
      const els = [...document.querySelectorAll('flt-semantics')].filter(e => {
        const t = ${SEM_TEXT};
        const r = e.getBoundingClientRect();
        return re.test(t) && r.width > 0 && r.height > 0;
      });
      const tap = (e) => e.getAttribute('role') === 'button' || e.hasAttribute('flt-tappable') ? 1 : 0;
      els.sort((a, b) => tap(b) - tap(a));
      const e = els[${n}];
      if (!e) return null;
      e.scrollIntoView({block: 'center'});
      const r = e.getBoundingClientRect();
      const left = ${opt.left ? 'true' : 'false'};
      return { x: r.left + (left ? Math.min(32, r.width / 2) : r.width / 2), y: r.top + (left ? Math.min(32, r.height / 2) : r.height / 2) };
    })()`);
    if (!rect) return false;
    await sleep(150);
    await tapAt(rect.x, rect.y);
    await sleep(400);
    return true;
  }
  /// Klik kolom isian ke-n (urutan dari atas) lalu ganti isinya dengan [text].
  async function fill(n, text) {
    await enableSem();
    const rect = await ev(`(() => {
      const els = [...document.querySelectorAll('flt-semantics')].filter(e => ${INNER_INPUT})
        .filter(e => { const r = e.getBoundingClientRect(); return r.width > 0 && r.height > 0; });
      els.sort((a, b) => a.getBoundingClientRect().top - b.getBoundingClientRect().top);
      const e = els[${n}];
      if (!e) return null;
      e.scrollIntoView({block: 'center'});
      const r = e.getBoundingClientRect();
      return { x: r.left + Math.min(40, r.width / 2), y: r.top + r.height / 2 };
    })()`);
    if (!rect) return false;
    await tapAt(rect.x, rect.y);
    await sleep(350);
    await s('Input.dispatchKeyEvent', { type: 'keyDown', key: 'a', code: 'KeyA', modifiers: 2, windowsVirtualKeyCode: 65 });
    await s('Input.dispatchKeyEvent', { type: 'keyUp', key: 'a', code: 'KeyA', modifiers: 2, windowsVirtualKeyCode: 65 });
    await s('Input.insertText', { text });
    await sleep(300);
    return true;
  }
  const go = async (route) => { await ev(`location.hash = ${JSON.stringify('#' + route)}`); await sleep(1500); };
  const shot = async (file) => {
    const r = await s('Page.captureScreenshot', { format: 'png' });
    fs.writeFileSync(file, Buffer.from(r.data, 'base64'));
  };
  return { s, ev, texts, allText, has, waitFor, click, fill, tapAt, go, shot, errors, sid,
    open: async (url) => { await s('Page.navigate', { url }); } };
}

/// Masuk lewat formulir login (berlaku untuk build rilis maupun demo).
async function loginForm(p, base, email, password) {
  await p.open(`${base}/?zoom=100#/login`);
  await p.waitFor(/Masuk/, 30000);
  await sleep(1500);
  await p.fill(0, email);
  await p.fill(1, password);
  await p.click(/^Masuk$/);
  // Tunggu sampai keluar dari halaman login (memuat data bisa beberapa detik).
  for (let i = 0; i < 60; i++) {
    await sleep(500);
    const h = await p.ev('location.hash');
    if (!h.startsWith('#/login')) break;
  }
  await sleep(1500);
}

module.exports = { launch, newPage, loginForm, sleep };
