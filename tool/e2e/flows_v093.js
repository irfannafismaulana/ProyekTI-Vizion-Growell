// Uji fitur v0.9.3 lewat klik di aplikasi (Supabase LOKAL), hasil dicek ke database:
// mode offline, ubah/hapus anak, chat (foto, belum dibaca, hapus), lapor komentar, layar Kelola admin.
// Pakai: node flows_v093.js <base url> <folder keluaran>   (jalankan `npx supabase db reset` sesudahnya)
const path = require('path');
const fs = require('fs');
const { execFileSync } = require('child_process');
const { launch, newPage, loginForm, sleep } = require('./harness');
const [BASE, OUT] = process.argv.slice(2);
fs.mkdirSync(OUT, { recursive: true });
const sql = (q) => execFileSync('docker', ['exec', 'supabase_db_growell', 'psql', '-U', 'postgres', '-qtAc', q]).toString().trim();
const until = async (f, ms = 12000) => { const end = Date.now() + ms; while (Date.now() < end) { if (await f()) return true; await sleep(300); } return false; };
const RANI = '10000000-0000-4000-8000-000000000001', FITRI = '10000000-0000-4000-8000-000000000002', SARAH = '10000000-0000-4000-8000-000000000014';
const PNG = path.resolve(OUT, 'uji.png');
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
  if (!good) console.log([...errs, 'layar: ' + (await p.texts()).slice(0, 14).map((x) => x.replace(/\s+/g, ' ').slice(0, 50)).join(' | ')].map((x) => '      ' + x).join('\n'));
  await p.shot(path.join(OUT, `v093_${name.replace(/[^a-z0-9]+/gi, '_')}.png`)).catch(() => {});
}
async function login(b, user) {
  const p = await newPage(b, { height: 915 });
  await loginForm(p, BASE, `${user}@demo.id`, 'demo123');
  return p;
}
/// Putus/sambung server saja (aplikasinya tetap bisa dibuka, seperti APK tanpa internet).
const net = async (p, on) => { await p.s('Network.enable'); await p.s('Network.setBlockedURLs', { urls: on ? [] : ['*127.0.0.1:54321*'] }); };
const NET = /Failed to fetch|ClientException|ERR_BLOCKED|net::|WebSocket|RealtimeSubscribe/i;

(async () => {
  sql(`update profiles set consent_version='2026-12-31b', consent_at=now() where email in ('rani@demo.id','sarah@demo.id','admin@demo.id')`);
  // Bersihkan sisa uji sebelumnya, lalu siapkan data uji sendiri.
  sql(`delete from reel_comments where body like '%(uji)'; delete from posyandu where name='Posyandu Uji'; delete from consult_messages where body='Salah kirim uji' or (deleted_at is not null and sender_id='${RANI}') or image_path is not null;
    update profiles set verified=true where email='rina@demo.id';
    delete from children where id='c_uji93';
    insert into children(id,parent_id,name,sex,birth_date,posyandu) select 'c_uji93',parent_id,'Anak Uji',sex,birth_date,posyandu from children where id='c_abiyu'`);
  sql(`update consult_threads set parent_read_at=now(), doctor_read_at=now()`);
  sql(`select set_config('request.jwt.claims','{"sub":"${FITRI}","role":"authenticated"}',false); insert into reel_comments(reel_id,user_id,body) values ('r_mpasi','${FITRI}','Bayi 3 bulan boleh madu (uji)')`);
  const b = await launch(9613);
  console.log(`Versi yang diuji: ${(await (await fetch(BASE + '/version.json')).json()).version}`);
  try {
    const [rani, sarah, admin] = await Promise.all(['rani', 'sarah', 'admin'].map((u) => login(b, u)));
    const count = (t, w = "child_id='c_uji93'") => +sql(`select count(*) from ${t} where ${w}`);

    const m0 = count('measurements'), f0 = count('food_entries');
    await step('offline: ukur dan makan tersimpan di perangkat', rani, async () => {
      await net(rani, false);
      await rani.go('/child/c_uji93/measure');
      await rani.fill(0, '64'); await rani.fill(1, '6,9');
      await rani.click(/^Simpan Data$/);
      if (!(await rani.waitFor(/^Selesai$/, 20000))) return false;
      await rani.click(/^Selesai$/);
      await rani.go('/child/c_uji93/food/manual');
      await rani.click(/^Telur ayam rebus$/); await sleep(500);
      await rani.click(/Simpan Catatan Makan/);
      return (await rani.waitFor(/Tidak ada internet.*2 catatan menunggu/, 20000)) && count('measurements') === m0 && count('food_entries') === f0;
    }, { allow: NET });
    await step('offline: aplikasi dibuka ulang, data terakhir tetap terbaca', rani, async () => {
      await rani.open(`${BASE}/?zoom=100&x=1#/child/c_uji93`);
      return (await rani.waitFor(/Tidak ada internet.*2 catatan menunggu/, 45000)) && (await rani.has(/Pertumbuhan Anak Uji/)) && (await rani.has(/Diukur \d+ \w+ 20/));
    }, { allow: NET });
    await step('tersambung lagi: catatan terkirim sendiri, tepat satu kali', rani, async () => {
      await net(rani, true);
      const sent = await until(() => count('measurements') === m0 + 1 && count('food_entries') === f0 + 1, 45000);
      const cleared = await until(async () => !(await rani.has(/Tidak ada internet|menunggu dikirim/)), 8000);
      return sent && cleared;
    }, { allow: NET });

    await step('ubah nama anak', rani, async () => {
      await rani.go('/child/c_uji93/edit');
      await rani.fill(0, 'Anak Baru');
      await rani.click(/^Simpan Perubahan$/);
      const ok = await until(() => sql("select name from children where id='c_uji93'") === 'Anak Baru');
      return ok;
    });
    await step('hapus anak', rani, async () => {
      await rani.go('/child/c_uji93/edit');
      await rani.click(/^Hapus data anak$/); await sleep(600);
      await rani.click(/^Hapus permanen$/);
      return until(() => count('children', "id='c_uji93'") === 0);
    });

    await step('chat: foto terkirim ke penyimpanan', rani, async () => {
      await rani.go('/consult/t_seed');
      await rani.s('Page.setInterceptFileChooserDialog', { enabled: true });
      let chooser = null;
      b.listeners.push((j) => { if (j.method === 'Page.fileChooserOpened' && j.sessionId === rani.sid) chooser = j.params; });
      await rani.click(/Kirim foto/); await sleep(800);
      await rani.click(/^Pilih dari galeri$/);
      await until(() => chooser, 6000);
      await rani.s('DOM.enable');
      await rani.s('DOM.setFileInputFiles', { files: [PNG], backendNodeId: chooser.backendNodeId });
      return (await until(() => count('storage.objects', `bucket_id='chat-photos' and name like 't_seed/${RANI}/%'`) >= 1))
        && (await rani.waitFor(/Foto, ketuk untuk memperbesar/));
    });
    await step('chat: nakes melihat tanda belum dibaca, hilang setelah dibuka', sarah, async () => {
      await sarah.go('/app?tab=2'); await sleep(500);
      const badge = await sarah.waitFor(/^\d+\s+Pesan$/, 8000);
      await sarah.go('/consult/t_seed');
      const photo = await sarah.waitFor(/Foto, ketuk untuk memperbesar/, 8000);
      const read = await until(() => sql("select doctor_read_at > (select max(sent_at) from consult_messages where thread_id='t_seed') from consult_threads where id='t_seed'") === 't');
      if (!(badge && photo && read)) throw new Error(JSON.stringify({ badge, photo, read }));
      return true;
    });
    await step('chat: hapus pesan sendiri', rani, async () => {
      await rani.fill(0, 'Salah kirim uji'); await rani.click(/^Kirim$/);
      await until(() => count('consult_messages', "body='Salah kirim uji'") === 1);
      await sleep(600);
      const r = await rani.ev(`(() => { const e = [...document.querySelectorAll('flt-semantics')].filter(e => /Salah kirim uji/.test((e.getAttribute('aria-label')||'') + e.textContent)).pop(); const r = e.getBoundingClientRect(); return { x: r.right - 40, y: r.top + r.height/2 }; })()`); // gelembung pesan sendiri di kanan
      await rani.s('Input.dispatchMouseEvent', { type: 'mousePressed', ...r, button: 'left', clickCount: 1 }); await sleep(900);
      await rani.s('Input.dispatchMouseEvent', { type: 'mouseReleased', ...r, button: 'left', clickCount: 1 }); await sleep(600);
      await rani.click(/^Hapus$/);
      return (await until(() => count('consult_messages', "body='Salah kirim uji'") === 0)) && (await sarah.waitFor(/Pesan ini telah dihapus/, 8000));
    });

    await step('lapor komentar Reels', rani, async () => {
      await rani.go('/app?tab=1'); await sleep(1000);
      await rani.click(/^Komentar$/); await sleep(1200);
      await rani.click(/^Laporkan komentar$/); await sleep(800);
      await rani.click(/^Informasi kesehatan yang keliru$/);
      return until(() => count('comment_reports', 'true') === 1, 6000);
    });
    await step('admin Kelola: hapus komentar yang dilaporkan', admin, async () => {
      await admin.go('/app'); await admin.click(/^Kelola$/); await sleep(800);
      await admin.click(/^Laporan/);
      if (!(await admin.waitFor(/Bayi 3 bulan boleh madu/, 8000))) return false;
      await admin.click(/^Hapus$/); await sleep(600);
      if (await admin.has(/^Batal$/)) await admin.click(/^Hapus$/, 0);
      return until(() => count('reel_comments', "body like 'Bayi 3 bulan%'") === 0, 6000);
    });
    await step('admin Kelola: tambah posyandu', admin, async () => {
      await admin.click(/^Posyandu$/); await sleep(800);
      await admin.click(/^Tambah posyandu$/); await sleep(800);
      await admin.fill(0, 'Posyandu Uji'); await admin.fill(1, 'Kel. Uji');
      await admin.click(/^Simpan$/);
      return until(() => count('posyandu', "name='Posyandu Uji'") === 1, 6000);
    });
    await step('admin Kelola: cabut verifikasi nakes', admin, async () => {
      await admin.click(/^Pengguna$/); await sleep(800);
      await admin.fill(0, 'rina'); await sleep(600);
      await admin.click(/^Cabut$/); await sleep(800);
      await admin.shot(path.join(OUT, 'v093_dialog_cabut.png'));
      await admin.click(/^Cabut verifikasi$/);
      return until(() => sql("select verified from profiles where email='rina@demo.id'") === 'f', 6000);
    });
  } finally { b.close(); }
  console.log(`\n${fails} gagal`);
  process.exit(fails ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
