// Uji pendaftaran tiap peran lewat formulir (Supabase LOKAL), sampai akun baru bisa dipakai.
// Pakai: node flows_daftar.js <base url> <folder keluaran>
const path = require('path');
const fs = require('fs');
const { execFileSync } = require('child_process');
const { launch, newPage, sleep } = require('./harness');
const [BASE, OUT] = process.argv.slice(2);
fs.mkdirSync(OUT, { recursive: true });
const sql = (q) => execFileSync('docker', ['exec', 'supabase_db_growell', 'psql', '-U', 'postgres', '-qtAc', q]).toString().trim();
const until = async (f, ms = 15000) => { const end = Date.now() + ms; while (Date.now() < end) { if (await f()) return true; await sleep(300); } return false; };
const PNG = path.resolve(OUT, 'uji.png');
fs.writeFileSync(PNG, Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64'));
const stamp = Date.now(), mail = (k) => `daftar_${k}${stamp}@demo.id`;
let fails = 0;
async function step(name, p, fn) {
  const from = p.errors.length;
  let ok = false, note = '';
  try { ok = await fn(); } catch (e) { note = e.message; }
  const errs = p.errors.slice(from);
  const good = ok && !errs.length;
  if (!good) fails++;
  console.log(`${good ? 'OK   ' : 'GAGAL'} ${name}${note && ' — ' + note}`);
  if (!good) console.log([...errs, 'layar: ' + (await p.texts()).slice(0, 18).map((x) => x.replace(/\s+/g, ' ').slice(0, 60)).join(' | ')].map((x) => '      ' + x).join('\n'));
  await p.shot(path.join(OUT, `daftar_${name.replace(/[^a-z0-9]+/gi, '_')}.png`)).catch(() => {});
}
async function fillForm(b, p, { chip, email, str }) {
  await p.open(`${BASE}/?zoom=100#/register`);
  await p.waitFor(/Daftar ke Growell/, 30000); await sleep(1000);
  await p.click(chip); await sleep(500);
  const vals = ['Uji', 'Pendaftar', email, ...(str ? ['STR-UJI-001'] : []), 'rahasia123', 'rahasia123'];
  for (let i = 0; i < vals.length; i++) await p.fill(i, vals[i]);
  if (str) {
    await p.s('Page.setInterceptFileChooserDialog', { enabled: true });
    let ch = null;
    b.listeners.push((j) => { if (j.method === 'Page.fileChooserOpened' && j.sessionId === p.sid) ch = j.params; });
    await p.click(/Pilih Dokumen STR/);
    if (!(await until(() => ch, 6000))) throw new Error('pemilih berkas tidak terbuka');
    await p.s('DOM.enable'); await p.s('DOM.setFileInputFiles', { files: [PNG], backendNodeId: ch.backendNodeId });
    await p.waitFor(/uji\.png/, 6000);
  }
  const boxes = await p.ev(`[...document.querySelectorAll('[role="checkbox"]')].slice(-2).map(e => { const r = e.getBoundingClientRect(); return {x: r.left + r.width/2, y: r.top + r.height/2}; })`);
  for (const r of boxes) { await p.tapAt(r.x, r.y); await sleep(300); }
  await p.click(/^Daftar$/);
}
const profile = (email) => sql(`select role||' '||verified||' '||coalesce(consent_version,'-')||' '||(str_document_path is not null) from profiles where email='${email}'`);
const hash = (p) => p.ev('location.hash');

(async () => {
  const b = await launch(9617);
  console.log(`Versi yang diuji: ${(await (await fetch(BASE + '/version.json')).json()).version}`);
  try {
    const [a, c, d] = await Promise.all([1, 2, 3].map(() => newPage(b, { height: 1700 })));
    await Promise.all([
      (async () => {
        await step('orang tua: daftar langsung masuk beranda', a, async () => {
          await fillForm(b, a, { chip: /^Orang Tua$/, email: mail('ortu') });
          return (await until(() => profile(mail('ortu')) === 'parent false 2026-12-31b false')) && (await until(async () => (await hash(a)).startsWith('#/app')));
        });
        await step('orang tua: tambah anak pertama', a, async () => {
          await a.go('/child/new'); await sleep(600);
          await a.fill(0, 'Anak Pertama');
          await a.click(/^Perempuan$/);
          await a.click(/^Simpan Anak$/); await sleep(800);
          if (sql("select count(*) from children where name='Anak Pertama'") !== '0') throw new Error('tersimpan tanpa tanggal lahir');
          await sleep(4500); // pesan kesalahan hilang dulu
          await a.fill(1, ''); await sleep(900); // kolom tanggal membuka kalender (hari ini terpilih)
          await a.shot(path.join(OUT, 'daftar_tanggal.png'));
          await a.click(/^(OK|Oke)$/i); await sleep(700);
          await a.click(/^Simpan Anak$/);
          return until(() => sql("select count(*) from children where name='Anak Pertama'") === '1', 6000);
        });
        await step('email yang sudah terdaftar ditolak dengan jelas', a, async () => {
          const p = await newPage(b, { height: 1700 });
          await fillForm(b, p, { chip: /^Orang Tua$/, email: mail('ortu') });
          return p.waitFor(/Email sudah terdaftar/, 8000);
        });
      })(),
      step('remaja: daftar langsung masuk', c, async () => {
        await fillForm(b, c, { chip: /^Remaja$/, email: mail('remaja') });
        return (await until(() => profile(mail('remaja')) === 'teen false 2026-12-31b false')) && (await until(async () => (await hash(c)).startsWith('#/app')));
      }),
      step('nakes: daftar + dokumen STR, menunggu verifikasi', d, async () => {
        await fillForm(b, d, { chip: /^Tenaga Kesehatan$/, email: mail('nakes'), str: true });
        return (await until(() => profile(mail('nakes')) === 'health false 2026-12-31b true')) && (await until(async () => (await hash(d)).startsWith('#/pending')));
      }),
    ]);
    await step('nakes: diverifikasi lalu bisa masuk dashboard', d, async () => {
      sql(`update profiles set verified=true where email='${mail('nakes')}'`);
      await d.open(`${BASE}/?zoom=100&x=1#/app`);
      return d.waitFor(/^Dashboard$/, 30000);
    });
  } finally {
    b.close();
    sql(`delete from auth.users where email like 'daftar\\_%${stamp}@demo.id'`);
  }
  console.log(`\n${fails} gagal`);
  process.exit(fails ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
