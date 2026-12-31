// Uji fungsi lewat klik di aplikasi (Supabase LOKAL), hasil dicek langsung ke database.
// Pakai: node flows.js <base url> <folder keluaran>   (jalankan `npx supabase db reset` sesudahnya)
const path = require('path');
const fs = require('fs');
const { execSync } = require('child_process');
const { launch, newPage, loginForm, sleep } = require('./harness');
const [BASE, OUT] = process.argv.slice(2);
fs.mkdirSync(OUT, { recursive: true });
const sql = (q) => execSync(`docker exec supabase_db_growell psql -U postgres -tAc "${q.replace(/"/g, '\\"')}"`).toString().trim();
const RANI = '10000000-0000-4000-8000-000000000001';
const PNG = path.resolve(OUT, 'uji.png');
fs.writeFileSync(PNG, Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64'));
const KEY = 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH';

const results = [];
let fails = 0;
async function step(name, p, fn) {
  console.log("… " + name);
  await p.s('Page.bringToFront').catch(() => {});
  const errBefore = p.errors.length;
  try {
    const ok = await fn();
    const errs = p.errors.slice(errBefore);
    if (ok && errs.length === 0) { results.push(`OK    ${name}`); return; }
    fails++;
    results.push(`GAGAL ${name}${ok ? '' : ' (hasil tidak sesuai)'}`);
    for (const e of errs) results.push('      ' + e);
    results.push('      layar: ' + (await p.texts()).slice(0, 12).map((x) => x.replace(/\s+/g, ' ').slice(0, 50)).join(' | '));
  } catch (e) {
    fails++;
    results.push(`GAGAL ${name}: ${e.message}`);
  }
  await p.shot(path.join(OUT, `flow_${name.replace(/[^a-z0-9]+/gi, '_')}.png`)).catch(() => {});
}
async function consent(p) {
  if (!(await p.has(/Sebelum mulai|Kebijakan kami diperbarui/))) return;
  const boxes = await p.ev(`[...document.querySelectorAll('[role="checkbox"]')].map(e => { e.scrollIntoView({block:'center'}); const r = e.getBoundingClientRect(); return {x: r.left + r.width/2, y: r.top + r.height/2}; })`);
  for (const r of boxes) { await p.tapAt(r.x, r.y); await sleep(300); }
  await p.click(/Setuju dan lanjutkan/);
  await sleep(2500);
}
async function login(b, user, pass = 'demo123') {
  const p = await newPage(b);
  await loginForm(p, BASE, `${user}@demo.id`, pass);
  await consent(p);
  return p;
}
/// Tab baru yang dibuka aplikasi (mis. ruang Jitsi) — dicek lewat daftar target.
async function openedUrls(b) {
  const { targetInfos } = await b.send('Target.getTargets');
  return targetInfos.map((t) => t.url);
}
/// Tutup tab Jitsi yang dibuka aplikasi agar tab yang diuji kembali aktif.
async function closeJitsi(b, p) {
  const { targetInfos } = await b.send('Target.getTargets');
  for (const t of targetInfos) if (t.type === 'page' && t.url.includes('meet.jit.si')) await b.send('Target.closeTarget', { targetId: t.targetId }).catch(() => {});
  await p.s('Page.bringToFront').catch(() => {});
  await sleep(800);
}

(async () => {
  sql("delete from consult_messages where body='Pesan uji dari klik UI'"); // sisa uji sebelumnya
  const b = await launch(9612);
  console.log(`Versi yang diuji: ${(await (await fetch(BASE + '/version.json')).json()).version}`);
  try {
    // ================================================== Daftar akun baru (formulir + persetujuan)
    const reg = await newPage(b);
    const email = `baru${Date.now()}@demo.id`;
    await step('daftar akun baru: persetujuan wajib dicentang', reg, async () => {
      await reg.open(`${BASE}/?zoom=100#/register`);
      await reg.waitFor(/Daftar ke Growell/, 30000);
      await sleep(1000);
      await reg.fill(0, 'Ibu');
      await reg.fill(1, 'Uji Daftar');
      await reg.fill(2, email);
      await reg.fill(3, 'rahasia123');
      await reg.fill(4, 'rahasia123');
      await reg.click(/^Daftar$/);
      await sleep(1500);
      const refused = await reg.has(/Centang persetujuan/);
      const none = sql(`select count(*) from profiles where email='${email}'`) === '0';
      // Chip peran juga ber-role checkbox: dua yang terakhir adalah kotak persetujuan.
      const boxes = await reg.ev(`[...document.querySelectorAll('[role="checkbox"]')].slice(-2).map(e => { e.scrollIntoView({block:'center'}); const r = e.getBoundingClientRect(); return {x: r.left + r.width/2, y: r.top + r.height/2}; })`);
      for (const r of boxes) { await reg.tapAt(r.x, r.y); await sleep(300); }
      await reg.click(/^Daftar$/);
      for (let i = 0; i < 30 && sql(`select coalesce(consent_version,'') from profiles where email='${email}'`) === ''; i++) await sleep(500);
      const saved = sql(`select consent_version from profiles where email='${email}'`) === '2026-12-31b';
      results.push(`      (ditolak tanpa centang: ${refused && none}; persetujuan tersimpan: ${saved})`);
      return refused && none && saved;
    });
    await step('akun baru: hapus akun dari Pengaturan', reg, async () => {
      if (sql(`select count(*) from profiles where email='${email}' and role='parent'`) !== '1') return false; // akun harus benar-benar ada dulu
      await reg.go('/settings');
      await sleep(1000);
      await reg.click(/^Hapus akun$/);
      await sleep(800);
      await reg.fill(0, 'HAPUS');
      await reg.click(/^Hapus permanen$/);
      for (let i = 0; i < 30 && sql(`select count(*) from profiles where email='${email}'`) !== '0'; i++) await sleep(500);
      await sleep(1000);
      const gone = sql(`select count(*) from auth.users where email='${email}'`) === '0';
      return gone && (await reg.ev('location.hash')).startsWith('#/login');
    });

    // ================================================== Orang tua
    const rani = await login(b, 'rani');
    await step('catat tinggi & berat', rani, async () => {
      const before = +sql("select count(*) from measurements where child_id='c_abiyu'");
      await rani.go('/child/c_abiyu/measure');
      await rani.fill(0, '64');
      await rani.fill(1, '6,9');
      await rani.click(/^Simpan Data$/);
      await rani.waitFor(/^Selesai$/, 10000);
      await sleep(1200);
      const ok = +sql("select count(*) from measurements where child_id='c_abiyu'") === before + 1;
      await rani.click(/^Selesai$/);
      await sleep(800);
      return ok && !(await rani.ev('location.hash')).includes('/measure');
    });
    await step('catat makan manual', rani, async () => {
      const before = +sql("select count(*) from food_entries where child_id='c_abiyu'");
      await rani.go('/child/c_abiyu/food/manual');
      await rani.click(/^Telur ayam rebus$/);
      await sleep(600);
      await rani.click(/Simpan Catatan Makan/);
      await sleep(2500);
      return +sql("select count(*) from food_entries where child_id='c_abiyu'") > before;
    });
    await step('kirim pesan konsultasi', rani, async () => {
      await rani.go('/consult/t_seed');
      await rani.fill(0, 'Pesan uji dari klik UI');
      await rani.click(/^Kirim$/);
      await sleep(2000);
      return sql("select count(*) from consult_messages where body='Pesan uji dari klik UI'") === '1';
    });
    await step('video call: undangan terkirim ke chat & ruang Jitsi terbuka', rani, async () => {
      await rani.go('/call/10000000-0000-4000-8000-000000000014?video=1');
      await sleep(1000);
      await rani.click(/^Mulai video call$/);
      await sleep(3000);
      const msg = sql("select body from consult_messages where thread_id='t_seed' and body like '%meet.jit.si%' order by sent_at desc limit 1");
      const urls = await openedUrls(b);
      const opened = urls.some((u) => u.includes('meet.jit.si/GrowellKonsultasi'));
      results.push(`      (pesan: ${msg.slice(0, 90)}…; tab Jitsi terbuka: ${opened})`);
      await closeJitsi(b, rani);
      return msg.includes('https://meet.jit.si/GrowellKonsultasi') && opened;
    });
    await step('asisten AI menjawab', rani, async () => {
      await rani.go('/assistant');
      const before = (await rani.texts()).length;
      await rani.click(/^Sumber protein hewani$/);
      let answered = false;
      for (let i = 0; i < 60 && !answered; i++) { await sleep(1000); answered = (await rani.texts()).length > before + 1; }
      return answered && !(await rani.has(/tidak tersedia|gagal/i));
    });
    await step('komentar Reels: tulis & jumlah tampil', rani, async () => {
      await rani.go('/app?tab=1');
      await sleep(1500);
      await rani.click(/^Komentar$/);
      await sleep(1200);
      await rani.fill(0, 'Komentar dari uji klik');
      await rani.click(/Kirim komentar/);
      await sleep(2000);
      return sql("select count(*) from reel_comments where body='Komentar dari uji klik'") === '1' && (await rani.has(/Komentar dari uji klik/));
    });
    await step('Pengaturan: ubah data diri', rani, async () => {
      await rani.go('/app'); await sleep(500);
      await rani.go('/settings'); await sleep(800);
      await rani.click(/^Data diri$/);
      await sleep(800);
      await rani.fill(0, 'Rani Lestari Uji');
      await rani.click(/^Simpan$/);
      const toast = await rani.waitFor(/Data diri diperbarui/, 8000);
      const ok = sql(`select name from profiles where id='${RANI}'`) === 'Rani Lestari Uji';
      sql(`update profiles set name='Rani Lestari' where id='${RANI}'`);
      return ok && toast;
    });
    await step('Pengaturan: buka Kebijakan Privasi', rani, async () => {
      await rani.go('/settings'); await sleep(800);
      await rani.click(/^Kebijakan Privasi/);
      await sleep(1000);
      return rani.has(/Data yang kami kumpulkan/);
    });
    await step('foto anak dari beranda', rani, async () => {
      await rani.go('/app'); await sleep(1000);
      await rani.s('Page.setInterceptFileChooserDialog', { enabled: true });
      let chooser = null;
      b.listeners.push((j) => { if (j.method === 'Page.fileChooserOpened' && j.sessionId === rani.sid) chooser = j.params; });
      await rani.click(/Ganti foto Abiyu/, 0, { left: true });
      await sleep(800);
      await rani.click(/^Pilih dari galeri$/);
      for (let i = 0; i < 20 && !chooser; i++) await sleep(250);
      if (!chooser) return false;
      await rani.s('DOM.enable');
      await rani.s('DOM.setFileInputFiles', { files: [PNG], backendNodeId: chooser.backendNodeId });
      for (let i = 0; i < 30; i++) { await sleep(500); if (sql("select coalesce(photo_path,'') from children where id='c_abiyu'") !== '') break; }
      await rani.s('Page.setInterceptFileChooserDialog', { enabled: false });
      return sql("select photo_path from children where id='c_abiyu'").startsWith('c/c_abiyu/');
    });

    // ================================================== Kata sandi (sesi sendiri)
    const pw = await login(b, 'rani');
    await step('kata sandi lama salah ditolak', pw, async () => {
      await pw.go('/settings'); await sleep(800);
      await pw.click(/^Ganti kata sandi$/); await sleep(800);
      await pw.fill(0, 'salah1234'); await pw.fill(1, 'SandiUji123'); await pw.fill(2, 'SandiUji123');
      await pw.click(/^Simpan$/);
      const shown = await pw.waitFor(/Kata sandi lama salah/, 10000);
      await pw.click(/^Batal$/); await sleep(500);
      return shown;
    });
    await step('ganti kata sandi + pesan berhasil', pw, async () => {
      await pw.click(/^Ganti kata sandi$/); await sleep(800);
      await pw.fill(0, 'demo123'); await pw.fill(1, 'SandiUji123'); await pw.fill(2, 'SandiUji123');
      await pw.click(/^Simpan$/);
      const ok = await pw.waitFor(/Kata sandi berhasil diganti/, 10000);
      const r = await fetch('http://127.0.0.1:54321/auth/v1/token?grant_type=password', { method: 'POST', headers: { apikey: KEY, 'Content-Type': 'application/json' }, body: JSON.stringify({ email: 'rani@demo.id', password: 'SandiUji123' }) });
      const j = await r.json();
      await fetch('http://127.0.0.1:54321/auth/v1/user', { method: 'PUT', headers: { apikey: KEY, Authorization: `Bearer ${j.access_token}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ password: 'demo123' }) });
      return ok && !!j.access_token;
    });

    // ================================================== Kuis antar-perangkat
    const dina = await login(b, 'dina');
    let code = null;
    await step('kuis: host membuat ruang', rani, async () => {
      await rani.go('/quiz'); await sleep(800);
      await rani.click(/^Buat Ruang$/);
      for (let i = 0; i < 30 && !code; i++) { await sleep(500); code = sql(`select code from quiz_rooms where host_id='${RANI}' and status='lobby' order by created_at desc limit 1`) || null; }
      return !!code && (await rani.has(new RegExp(code)));
    });
    await step('kuis: teman bergabung dengan kode', dina, async () => {
      await dina.go('/quiz/join');
      await dina.fill(0, code);
      await dina.click(/^Gabung Ruang$/);
      await sleep(3000);
      return sql(`select count(*) from quiz_room_players p join quiz_rooms r on r.id=p.room_id where r.code='${code}'`) === '2';
    });
    await step('kuis: host memulai', rani, async () => {
      await sleep(1500);
      await rani.click(/Mulai/);
      await sleep(4000);
      return ['countdown', 'question', 'reveal'].includes(sql(`select status from quiz_rooms where code='${code}'`));
    });

    // ================================================== Nakes
    const sarah = await login(b, 'sarah');
    await step('nakes: cari anak & detail (BB/TB)', sarah, async () => {
      await sarah.go('/app'); await sleep(800);
      await sarah.click(/Cari nama anak atau orang tua/); await sleep(1000);
      await sarah.fill(0, 'Gilang'); await sleep(800);
      await sarah.click(/^Lihat detail$/); await sleep(1200);
      const all = await sarah.allText();
      return /BB\/TB \+3,57/.test(all) && /Indikasi gizi lebih/.test(all);
    });
    await step('nakes: tulis rekomendasi gizi', sarah, async () => {
      const before = +sql("select count(*) from child_recommendations where child_id='c_gilang'");
      await sarah.click(/^Rekomendasi gizi$/); await sleep(1200);
      await sarah.fill(0, 'Kurangi minuman manis dan camilan kemasan (uji UI).');
      await sarah.click(/^Simpan rekomendasi$/); await sleep(2500);
      return +sql("select count(*) from child_recommendations where child_id='c_gilang'") === before + 1;
    });
    await step('nakes: mulai video call dari jadwal', sarah, async () => {
      for (let k = 0; k < 5 && (await sarah.click(/^Kembali$/)); k++) await sleep(700);
      await sarah.click(/^Konsultasi$/); await sleep(1200);
      const before = (await openedUrls(b)).filter((u) => u.includes('meet.jit.si')).length;
      if (!(await sarah.click(/^Mulai video call$/))) return false;
      await sleep(3000);
      const after = (await openedUrls(b)).filter((u) => u.includes('meet.jit.si')).length;
      const msg = sql("select body from consult_messages where sender_id='10000000-0000-4000-8000-000000000014' and body like '%meet.jit.si%' order by sent_at desc limit 1");
      await closeJitsi(b, sarah);
      return after > before && msg.includes('dimulai');
    });
    await step('nakes: ekspor rekap CSV', sarah, async () => {
      for (let k = 0; k < 5 && (await sarah.click(/^Kembali$/)); k++) await sleep(500);
      await sarah.click(/^Menu$/); await sleep(800);
      await sarah.click(/^Ekspor Rekap$/); await sleep(1000);
      await sarah.click(/CSV/); await sleep(1500);
      return !(await sarah.has(/gagal/i));
    });

    // ================================================== Admin
    const admin = await login(b, 'admin');
    await step('admin: verifikasi STR', admin, async () => {
      await admin.go('/admin'); await sleep(1000);
      sql("update profiles set verified=true where email='rina@demo.id'"); // hanya Candra & Dewi yang menunggu
      await admin.go('/app'); await admin.go('/admin'); await sleep(1000);
      const waiting = +sql("select count(*) from profiles where role='health' and not verified");
      await admin.click(/^Verifikasi$/); await sleep(2500);
      return +sql("select count(*) from profiles where role='health' and not verified") === waiting - 1;
    });
  } finally {
    b.close();
  }
  console.log(results.join('\n'));
  console.log(`\n${fails} gagal`);
  process.exit(fails ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
