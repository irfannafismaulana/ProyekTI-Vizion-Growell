// Buka setiap halaman untuk setiap peran; catat exception, error konsol, dan teks "khusus uji".
// Pakai: node crawl.js <base url> <folder keluaran> [sandi=demo123]
const path = require('path');
const fs = require('fs');
const { launch, newPage, loginForm, sleep } = require('./harness');
const [BASE, OUT, PASS = 'demo123'] = process.argv.slice(2);
fs.mkdirSync(OUT, { recursive: true });
const SARAH = '10000000-0000-4000-8000-000000000014';

const plan = {
  rani: ['/app', '/app?tab=1', '/app?tab=2', '/app?tab=3', '/notifications', '/assistant', '/reminders', '/settings', '/privacy', '/terms',
    '/child/new', '/child/c_abiyu', '/child/c_alya', '/child/c_abiyu/edit', '/child/c_abiyu/measure', '/child/c_abiyu/food/manual', '/child/c_abiyu/nutrition',
    '/child/c_abiyu/recipes', '/recipe/bubur_hati', '/articles', '/article/a1', '/consult/note/n_seed', '/consult/t_seed',
    `/call/${SARAH}`, `/call/${SARAH}?video=1`, '/quiz', '/quiz/create', '/quiz/join', '/quiz/leaderboard'],
  wulan: ['/app', '/child/c_gilang', '/notifications'],
  dina: ['/app', '/app?tab=1', '/app?tab=2', '/app?tab=3', '/quiz/leaderboard', '/articles'],
  sarah: ['/app', '/app?tab=1', '/app?tab=2', '/app?tab=3', '/settings', '/notifications', '/nakes/child/c_gilang', '/nakes/note/t_seed', '/nakes/videos/new', '/consult/t_seed'],
  admin: ['/app', '/app?tab=1', '/app?tab=2', '/app?tab=3', '/admin', '/settings'],
  candra: ['/pending'],
  dewi: ['/pending'],
};
const forbidden = { rani: ['/admin', '/nakes/child/c_abiyu'], dina: ['/child/c_abiyu', '/assistant'], sarah: ['/admin', '/child/new'] };
// Teks yang tidak boleh tampil di build rilis.
const testOnly = /(akun demo|demo123|prototype|simulasi|contoh fiktif|mode lokal|127\.0\.0\.1|supabase\.co|STR-CONTOH|Puskesmas Contoh|RS Contoh|Bot Rina|Bot Adi|Draf)/i;

async function acceptConsent(p) {
  if (!(await p.has(/Sebelum mulai|Kebijakan kami diperbarui/))) return false;
  const boxes = await p.ev(`[...document.querySelectorAll('flt-semantics[role="checkbox"], [role="checkbox"]')].map(e => { e.scrollIntoView({block:'center'}); const r = e.getBoundingClientRect(); return {x: r.left + r.width/2, y: r.top + r.height/2}; })`);
  for (const r of boxes) { await p.tapAt(r.x, r.y); await sleep(300); }
  await p.click(/Setuju dan lanjutkan/);
  await sleep(2500);
  return true;
}

(async () => {
  const b = await launch(9611);
  console.log(`Versi yang diuji: ${(await (await fetch(BASE + '/version.json')).json()).version}`);
  const report = [], reports = [];
  let problems = 0;
  try {
    // Tiap peran punya konteks browser sendiri: dijalankan 3 sekaligus.
    const visit = async ([user, routes]) => {
      const report = [];
      reports.push(report);
      const p = await newPage(b);
      await loginForm(p, BASE, `${user}@demo.id`, PASS);
      const consent = await acceptConsent(p);
      const hash = await p.ev('location.hash');
      const loggedIn = !hash.startsWith('#/login');
      if (!loggedIn) problems++;
      report.push(`\n== ${user} (login ${loggedIn ? 'ok' : 'GAGAL'}${consent ? ', persetujuan diisi' : ''})`);
      if (!loggedIn) { await p.shot(path.join(OUT, `login_${user}.png`)); return; }
      for (const r of routes) {
        const before = p.errors.length;
        await p.go(r);
        await sleep(1200);
        const all = await p.allText();
        const hit = all.match(testOnly);
        const newErr = p.errors.slice(before);
        const bad = newErr.length > 0 || !!hit;
        if (bad) problems++;
        report.push(`${bad ? 'MASALAH' : 'ok     '} ${r.padEnd(40)}${hit ? '  teks uji: "' + hit[0] + '"' : ''}`);
        for (const e of newErr) report.push('         ' + e);
        if (bad) await p.shot(path.join(OUT, `crawl_${user}_${r.replace(/[^a-z0-9]+/gi, '_')}.png`));
      }
      for (const r of forbidden[user] || []) {
        await p.go(r);
        await sleep(800);
        const h = await p.ev('location.hash');
        const blocked = !h.startsWith('#' + r);
        if (!blocked) problems++;
        report.push(`${blocked ? 'ok     ' : 'MASALAH'} (dilarang) ${r} → ${h}`);
      }
    };
    const todo = Object.entries(plan);
    await Promise.all([1, 2, 3].map(async () => { while (todo.length) await visit(todo.shift()); }));
    // Halaman publik tanpa login.
    const anon = await newPage(b);
    await anon.open(`${BASE}/?zoom=100#/login`);
    await anon.waitFor(/Masuk/, 30000);
    await sleep(1500);
    const loginText = await anon.allText();
    const hit = loginText.match(testOnly);
    if (hit) problems++;
    report.push(`\n== tanpa login\n${hit ? 'MASALAH' : 'ok     '} /login${hit ? '  teks uji: "' + hit[0] + '"' : ''}`);
    await anon.shot(path.join(OUT, 'login.png'));
    for (const r of ['/register', '/forgot', '/privacy', '/terms', '/demo/u_rani']) {
      await anon.go(r);
      await sleep(1000);
      const h = await anon.ev('location.hash');
      const t = await anon.allText();
      const leak = t.match(testOnly);
      const okRoute = r === '/demo/u_rani' ? h.startsWith('#/login') : h.startsWith('#' + r);
      if (!okRoute || leak) problems++;
      report.push(`${okRoute && !leak ? 'ok     ' : 'MASALAH'} ${r.padEnd(14)} → ${h}${leak ? '  teks uji: "' + leak[0] + '"' : ''}`);
      await anon.shot(path.join(OUT, `anon_${r.replace(/[^a-z0-9]+/gi, '_')}.png`));
    }
  } finally {
    b.close();
  }
  console.log([...reports.flat(), ...report].join('\n'));
  console.log(`\n${problems} masalah`);
  process.exit(problems ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
