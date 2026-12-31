// Uji alur yang belum tercakup flows.js / flows_v093.js (Supabase LOKAL):
// lupa password (OTP email), perbaiki/hapus ukuran, offline dengan sesi kedaluwarsa,
// STR (unggah, minta perbaikan), jadwal nakes, unggah & hapus video.
// Pakai: node flows_lain.js <base url> <folder keluaran> <publishable key lokal>
const path = require('path');
const fs = require('fs');
const { execFileSync } = require('child_process');
const { launch, newPage, loginForm, sleep } = require('./harness');
const [BASE, OUT, KEY] = process.argv.slice(2);
fs.mkdirSync(OUT, { recursive: true });
const API = 'http://127.0.0.1:54321', MAIL = 'http://127.0.0.1:54324';
const sql = (q) => execFileSync('docker', ['exec', 'supabase_db_growell', 'psql', '-U', 'postgres', '-qtAc', q]).toString().trim();
const until = async (f, ms = 12000) => { const end = Date.now() + ms; while (Date.now() < end) { if (await f()) return true; await sleep(300); } return false; };
const SARAH = '10000000-0000-4000-8000-000000000014';
const PNG = path.resolve(OUT, 'uji.png'), VID = path.resolve(OUT, 'uji.mp4');
fs.writeFileSync(PNG, Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64'));

let fails = 0;
async function step(name, p, fn, { allow } = {}) {
  const from = p.errors.length;
  let ok = false, note = '';
  try { ok = await fn(); } catch (e) { note = e.message; }
  const errs = p.errors.slice(from).filter((e) => !(allow && allow.test(e)));
  const good = ok && !errs.length;
  if (!good) fails++;
  console.log(`${good ? 'OK   ' : 'GAGAL'} ${name}${note && ' — ' + note}`);
  if (!good) console.log([...errs, 'layar: ' + (await p.texts()).slice(0, 16).map((x) => x.replace(/\s+/g, ' ').slice(0, 60)).join(' | ')].map((x) => '      ' + x).join('\n'));
  await p.shot(path.join(OUT, `lain_${name.replace(/[^a-z0-9]+/gi, '_')}.png`)).catch(() => {});
}
async function choose(b, p, file, open) {
  await p.s('Page.setInterceptFileChooserDialog', { enabled: true });
  let ch = null;
  b.listeners.push((j) => { if (j.method === 'Page.fileChooserOpened' && j.sessionId === p.sid) ch = j.params; });
  await open();
  if (!(await until(() => ch, 6000))) throw new Error('pemilih berkas tidak terbuka');
  await p.s('DOM.enable');
  await p.s('DOM.setFileInputFiles', { files: [file], backendNodeId: ch.backendNodeId });
  await p.s('Page.setInterceptFileChooserDialog', { enabled: false });
}
const login = async (b, email, height = 1100, pass = 'demo123') => { const p = await newPage(b, { height }); await loginForm(p, BASE, email, pass); return p; };

async function password(b) {
  const email = `lupa${Date.now()}@demo.id`;
  await fetch(API + '/auth/v1/signup', { method: 'POST', headers: { apikey: KEY, 'Content-Type': 'application/json' }, body: JSON.stringify({ email, password: 'PasswordLama1', data: { name: 'Uji Lupa', role: 'parent' } }) });
  const p = await newPage(b);
  await step('lupa password: kode dari email, password baru berlaku', p, async () => {
    await p.open(`${BASE}/?zoom=100#/forgot`);
    await p.waitFor(/^Kirim$/, 30000); await sleep(1000);
    await p.fill(0, email); await p.click(/^Kirim$/);
    let code;
    await until(async () => {
      const l = await (await fetch(`${MAIL}/api/v1/search?query=${encodeURIComponent('to:' + email)}`)).json();
      if (!l.messages?.length) return false;
      const m = await (await fetch(`${MAIL}/api/v1/message/${l.messages[0].ID}`)).json();
      return (code = (m.Text || m.HTML).match(/\b\d{6}\b/)?.[0]);
    });
    if (!code) throw new Error('email kode tidak tiba');
    await p.waitFor(/Verifikasi kode/, 8000);
    await p.fill(0, '000000' === code ? '111111' : '000000'); await p.click(/^Kirim$/); await sleep(1500);
    const refused = !(await p.has(/Masukkan password baru dan/));
    await p.fill(0, code); await p.click(/^Kirim$/);
    if (!(await p.waitFor(/Masukkan password baru dan/, 8000))) return false;
    await p.fill(0, 'PasswordBaru2'); await p.fill(1, 'PasswordBaru2'); await p.click(/^Simpan$/);
    await until(async () => (await p.ev('location.hash')).startsWith('#/login'), 10000);
    const tok = async (password) => (await fetch(API + '/auth/v1/token?grant_type=password', { method: 'POST', headers: { apikey: KEY, 'Content-Type': 'application/json' }, body: JSON.stringify({ email, password }) })).status;
    return refused && (await tok('PasswordBaru2')) === 200 && (await tok('PasswordLama1')) === 400;
  }, { allow: /otp|token|AuthApi/i });
  sql(`delete from auth.users where email='${email}'`);
}

async function parent(b) {
  const p = await login(b, 'rani@demo.id', 2000);
  const rows = () => sql("select count(*)||' '||coalesce(max(weight_kg),0) from measurements where child_id='c_uji_lain'");
  await step('perbaiki pengukuran lama', p, async () => {
    await p.go('/child/c_uji_lain'); await sleep(800);
    await p.click(/Ubah atau hapus pengukuran/); await sleep(500);
    await p.click(/^Perbaiki$/); await sleep(800);
    await p.fill(1, '6,8'); await p.click(/^Simpan Data$/);
    const ok = await until(() => rows() === '1 6.80' || rows() === '1 6.8', 8000);
    await p.click(/^Tutup$/); await sleep(800);
    if (!ok) throw new Error('isi database: ' + rows());
    return ok;
  });
  await step('hapus pengukuran', p, async () => {
    await p.click(/Ubah atau hapus pengukuran/);
    if (!(await p.waitFor(/^Perbaiki$/, 4000))) throw new Error('menu tidak terbuka');
    await p.click(/^Hapus$/);
    if (!(await p.waitFor(/Hapus pengukuran\?/, 4000))) throw new Error('konfirmasi tidak muncul');
    await sleep(400); await p.click(/^Hapus$/);
    return until(() => rows() === '0 0', 8000);
  });
  await step('offline setelah sesi login kedaluwarsa: tetap masuk, data terbaca', p, async () => {
    // Majukan jam peramban 3 jam (token berlaku 1 jam) dan putuskan server.
    await p.s('Page.addScriptToEvaluateOnNewDocument', { source: 'const _n=Date.now.bind(Date);const D=Date;window.Date=class extends D{constructor(...a){a.length?super(...a):super(_n()+108e5)}static now(){return _n()+108e5}};' });
    await p.s('Network.enable'); await p.s('Network.setBlockedURLs', { urls: ['*127.0.0.1:54321*'] });
    await p.open(`${BASE}/?zoom=100&x=2#/app`);
    const ok = await p.waitFor(/Tidak ada internet/, 60000);
    return ok && (await p.ev('location.hash')).startsWith('#/app') && (await p.has(/Abiyu/));
  }, { allow: /Failed to fetch|ClientException|ERR_BLOCKED|WebSocket|Realtime|AuthRetryable/i });
}

async function str(b) {
  const [admin, candra] = [await login(b, 'admin@demo.id'), await login(b, 'candra@demo.id')];
  const id = sql("select id from profiles where email='candra@demo.id'");
  await step('nakes: unggah dokumen STR', candra, async () => {
    await choose(b, candra, PNG, async () => { await candra.click(/[Uu]nggah/); });
    return until(() => sql(`select str_document_path from profiles where id='${id}'`) !== '', 10000);
  });
  await step('admin: minta perbaikan STR', admin, async () => {
    sql("update profiles set verified=true where email='dewi@demo.id'"); // hanya Candra yang menunggu
    await admin.go('/app'); await admin.go('/admin'); await sleep(1200);
    await admin.click(/^Minta perbaikan$/); await sleep(800);
    await admin.fill(0, 'Foto STR buram (uji)'); await admin.click(/^Kirim$/);
    return until(() => sql(`select str_review_note from profiles where id='${id}'`) === 'Foto STR buram (uji)', 8000);
  });
  await step('nakes: melihat catatan perbaikan', candra, () => candra.waitFor(/Foto STR buram/, 10000));
}

async function nakes(b) {
  const p = await login(b, 'sarah@demo.id', 2400);
  await step('nakes: buat dan batalkan jadwal', p, async () => {
    await p.go('/app'); await p.click(/Cari nama anak atau orang tua/); await sleep(1000);
    await p.fill(0, 'Gilang'); await sleep(800); await p.click(/^Lihat detail$/); await sleep(1200);
    await p.click(/^Jadwalkan konsultasi$/); await sleep(1000);
    await p.click(/^Simpan jadwal$/);
    const q = "select id||' '||status from appointments where child_id='c_gilang' and doctor_id='" + SARAH + "'";
    if (!(await until(() => sql(q).endsWith('terjadwal'), 8000))) throw new Error('jadwal tidak tersimpan: ' + sql(q));
    for (let k = 0; k < 4 && (await p.click(/^Kembali$/)); k++) await sleep(500);
    await p.go('/app?tab=0'); await p.go('/app?tab=1'); await sleep(800);
    await p.click(/^Batalkan jadwal$/); await sleep(700); await p.click(/^Batalkan$/);
    return until(() => sql(`select count(*) from appointments where doctor_id='${SARAH}' and status='dibatalkan'`) !== '0', 8000);
  });
  await step('nakes: unggah video, gambar sampul tampil', p, async () => {
    const data = await p.ev(`(async () => {
      const c = document.createElement('canvas'); c.width = 320; c.height = 200; const x = c.getContext('2d');
      let i = 0; const t = setInterval(() => { x.fillStyle = 'hsl(' + (i++ * 9) + ',80%,50%)'; x.fillRect(0, 0, 320, 200); }, 50);
      const type = ['video/mp4;codecs=avc1.42E01E', 'video/mp4', 'video/webm'].find((m) => MediaRecorder.isTypeSupported(m));
      const r = new MediaRecorder(c.captureStream(20), { mimeType: type }); const parts = [];
      r.ondataavailable = (e) => parts.push(e.data); r.start();
      await new Promise((k) => setTimeout(k, 3000)); await new Promise((k) => { r.onstop = k; r.stop(); }); clearInterval(t);
      return type + '|' + btoa(String.fromCharCode(...new Uint8Array(await new Blob(parts).arrayBuffer())));
    })()`);
    const [type, b64] = data.split('|');
    const file = type.includes('mp4') ? VID : VID.replace('.mp4', '.webm');
    fs.writeFileSync(file, Buffer.from(b64, 'base64'));
    await p.go('/nakes/videos/new'); await sleep(800);
    await choose(b, p, file, () => p.click(/Pilih Video/));
    await p.waitFor(/Ganti/, 10000);
    await p.fill(0, 'Video uji sampul'); await p.fill(1, 'Keterangan uji');
    await p.click(/^Unggah ke Reels$/);
    if (!(await until(() => sql("select count(*) from edu_videos where title='Video uji sampul'") === '1', 20000))) throw new Error('video tidak tersimpan (' + type + ')');
    await p.go('/app'); await p.go('/app?tab=3'); await sleep(600);
    await p.click(/[Vv]ideo [Ee]dukasi/); await sleep(4000);
    const vids = await p.ev("(() => { const all = []; const w = (r) => { for (const e of r.querySelectorAll('*')) { if (e.tagName === 'VIDEO') all.push(e.readyState); if (e.shadowRoot) w(e.shadowRoot); } }; w(document); return all; })()");
    if (!vids.some((s) => s >= 2)) throw new Error('sampul tidak dimuat ' + JSON.stringify(vids));
    return true;
  });
  const admin = await login(b, 'admin@demo.id');
  await step('admin: hapus video di Kelola', admin, async () => {
    await admin.go('/app'); await admin.click(/^Kelola$/); await sleep(600); await admin.click(/^Video$/);
    await sleep(1000);
    await admin.click(/Hapus video Video uji sampul/); await sleep(700); await admin.click(/^Hapus$/);
    return until(() => sql("select count(*) from edu_videos where title='Video uji sampul'") === '0', 8000);
  });
}

(async () => {
  sql(`update profiles set consent_version='2026-12-31b', consent_at=now() where email like '%@demo.id';
    delete from children where id='c_uji_lain'; delete from edu_videos where title='Video uji sampul'; delete from appointments where child_id='c_gilang' and doctor_id='${SARAH}';
    insert into children(id,parent_id,name,sex,birth_date,posyandu) select 'c_uji_lain',parent_id,'Uji Lain',sex,birth_date,posyandu from children where id='c_abiyu';
    insert into measurements(child_id,measured_on,weight_kg,height_cm,created_by) select id,birth_date+180,6.4,62,parent_id from children where id='c_uji_lain'`);
  const b = await launch(9616);
  console.log(`Versi yang diuji: ${(await (await fetch(BASE + '/version.json')).json()).version}`);
  try {
    // Dua kelompok sekaligus; akun dan datanya tidak bersinggungan.
    await Promise.all([(async () => { await password(b); await parent(b); })(), (async () => { await str(b); await nakes(b); })()]);
  } finally {
    b.close();
    sql(`delete from children where id='c_uji_lain'; delete from edu_videos where title='Video uji sampul'; delete from appointments where child_id='c_gilang' and doctor_id='${SARAH}'`);
  }
  console.log(`\n${fails} gagal`);
  process.exit(fails ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
