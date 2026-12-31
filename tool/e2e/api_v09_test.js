// Uji API fitur v0.9 (lokal): persetujuan, komentar & statistik reels, hapus akun.
const [URL, KEY] = process.argv.slice(2);
let pass = 0, fail = 0;
const check = (n, ok, d = '') => { ok ? pass++ : fail++; console.log(`${ok ? 'OK   ' : 'GAGAL'} ${n}${ok || !d ? '' : ' — ' + d}`); };
const H = (t, x = {}) => ({ apikey: KEY, Authorization: `Bearer ${t || KEY}`, 'Content-Type': 'application/json', ...x });
const req = async (m, p, t, b, x) => { const r = await fetch(URL + p, { method: m, headers: H(t, x), body: b === undefined ? undefined : JSON.stringify(b) }); const tx = await r.text(); let j; try { j = JSON.parse(tx); } catch { j = tx; } return { status: r.status, json: j, text: tx }; };
const login = async (e, pw = 'demo123') => { const r = await req('POST', '/auth/v1/token?grant_type=password', null, { email: e, password: pw }); return { token: r.json?.access_token, id: r.json?.user?.id }; };
const ok2 = (s) => s >= 200 && s < 300;
(async () => {
  const rani = await login('rani@demo.id'), fitri = await login('fitri@demo.id'), sarah = await login('sarah@demo.id');
  const c1 = await req('POST', '/rest/v1/reel_comments', rani.token, { reel_id: 'r_mpasi', body: 'Komentar uji API' }, { Prefer: 'return=representation' });
  check('orang tua menulis komentar', ok2(c1.status) && c1.json?.[0]?.author_name === 'Rani Lestari', c1.text);
  const cid = c1.json?.[0]?.id;
  await req('POST', '/rest/v1/reel_likes', fitri.token, { user_id: fitri.id, reel_id: 'r_mpasi' }, { Prefer: 'return=minimal' });
  const st = await req('POST', '/rest/v1/rpc/reel_stats', fitri.token, {});
  const row = (st.json || []).find((r) => r.reel_id === 'r_mpasi');
  check('statistik reels (1 suka, 1 komentar)', row && row.likes === 1 && row.comments === 1, st.text);
  const del1 = await req('DELETE', `/rest/v1/reel_comments?id=eq.${cid}`, fitri.token, undefined, { Prefer: 'return=representation' });
  check('orang tua lain tidak bisa menghapus komentar', Array.isArray(del1.json) && del1.json.length === 0, del1.text);
  const del2 = await req('DELETE', `/rest/v1/reel_comments?id=eq.${cid}`, sarah.token, undefined, { Prefer: 'return=representation' });
  check('nakes memoderasi (hapus) komentar', del2.json?.length === 1, del2.text);
  const anonStats = await req('POST', '/rest/v1/rpc/reel_stats', null, {});
  check('statistik tidak terbuka untuk anonim', !ok2(anonStats.status));

  const stamp = Date.now();
  const email = `hapus${stamp}@demo.id`;
  await req('POST', '/auth/v1/signup', null, { email, password: 'rahasia123', data: { name: 'Akun Hapus', role: 'parent' } });
  const u = await login(email, 'rahasia123');
  const cons = await req('PATCH', `/rest/v1/profiles?id=eq.${u.id}`, u.token, { consent_version: '2026-12-31b', consent_at: new Date().toISOString() }, { Prefer: 'return=representation' });
  check('akun baru mencatat persetujuan', cons.json?.[0]?.consent_version === '2026-12-31b', cons.text);
  const kid = `c_hapus${stamp}`;
  await req('POST', '/rest/v1/children', u.token, { id: kid, parent_id: u.id, name: 'Anak Hapus', sex: 'male', birth_date: new Date(Date.now() - 100 * 864e5).toISOString().slice(0, 10), posyandu: 'Posyandu Melati' });
  const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==', 'base64');
  const up = await fetch(`${URL}/storage/v1/object/avatars/c/${kid}/a.png`, { method: 'POST', headers: { apikey: KEY, Authorization: `Bearer ${u.token}`, 'Content-Type': 'image/png' }, body: png });
  const up2 = await fetch(`${URL}/storage/v1/object/avatars/u/${u.id}/a.png`, { method: 'POST', headers: { apikey: KEY, Authorization: `Bearer ${u.token}`, 'Content-Type': 'image/png' }, body: png });
  check('data & foto akun uji tersimpan', ok2(up.status) && ok2(up2.status));
  const noConfirm = await req('POST', '/functions/v1/account', u.token, { action: 'delete' });
  check('hapus akun tanpa konfirmasi ditolak', noConfirm.status === 400, `${noConfirm.status}`);
  const adm = await login('admin@demo.id');
  const admDel = await req('POST', '/functions/v1/account', adm.token, { action: 'delete', confirm: 'HAPUS' });
  check('akun admin tidak bisa dihapus', admDel.status === 403, `${admDel.status}`);
  const delAcc = await req('POST', '/functions/v1/account', u.token, { action: 'delete', confirm: 'HAPUS' });
  check('hapus akun berhasil', delAcc.status === 200 && delAcc.json?.deleted === true, `${delAcc.status} ${delAcc.text}`);
  check('akun terhapus tidak bisa login', !(await login(email, 'rahasia123')).token);
  const kidLeft = await req('GET', `/rest/v1/children?id=eq.${kid}&select=id`, sarah.token);
  check('data anak ikut terhapus', Array.isArray(kidLeft.json) && kidLeft.json.length === 0, kidLeft.text);
  const svc = process.env.SERVICE_KEY;
  if (svc) {
    const files = await fetch(`${URL}/storage/v1/object/list/avatars`, { method: 'POST', headers: { apikey: svc, Authorization: `Bearer ${svc}`, 'Content-Type': 'application/json' }, body: JSON.stringify({ prefix: `c/${kid}`, limit: 10 }) });
    const fj = await files.json();
    check('foto di Storage ikut terhapus', Array.isArray(fj) && fj.filter((f) => f.name).length === 0, JSON.stringify(fj).slice(0, 120));
  }
  console.log(`\n${pass} lolos, ${fail} gagal`);
})().catch((e) => { console.error(e); process.exit(2); });
