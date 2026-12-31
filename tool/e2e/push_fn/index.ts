// Uji Edge Function "notify" & "reminders" terhadap database LOKAL, dengan Google FCM tiruan.
// Tidak ada notifikasi yang terkirim. Jalankan lewat tool/e2e/push_fn/run.sh.
const URL_ = Deno.env.get("SUPABASE_URL")!, KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const serve = Deno.serve;
const handlers: ((r: Request) => Promise<Response>)[] = [];
// deno-lint-ignore no-explicit-any
(Deno as any).serve = (h: any) => { handlers.push(h); return {}; };

// Service account palsu; semua panggilan ke googleapis.com dicegat.
const kp = await crypto.subtle.generateKey({ name: "RSASSA-PKCS1-v1_5", modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: "SHA-256" }, true, ["sign", "verify"]) as CryptoKeyPair;
const pem = btoa(String.fromCharCode(...new Uint8Array(await crypto.subtle.exportKey("pkcs8", kp.privateKey))));
const env = Deno.env.get.bind(Deno.env);
// deno-lint-ignore no-explicit-any
(Deno.env as any).get = (k: string) => k === "FIREBASE_SERVICE_ACCOUNT"
  ? JSON.stringify({ project_id: "uji", client_email: "uji@uji", private_key: `-----BEGIN PRIVATE KEY-----\n${pem}\n-----END PRIVATE KEY-----` })
  : k === "CRON_SECRET" ? "rahasia-uji" : env(k);
let sent: { token: string; title: string; body: string; route?: string }[] = [];
const real = globalThis.fetch;
globalThis.fetch = (async (i: RequestInfo | URL, o?: RequestInit) => {
  const u = String(i instanceof Request ? i.url : i);
  if (u.includes("oauth2.googleapis.com")) return Response.json({ access_token: "x", expires_in: 3600 });
  if (u.includes("fcm.googleapis.com")) {
    const m = JSON.parse(o!.body as string).message;
    sent.push({ token: m.token, title: m.notification.title, body: m.notification.body, route: m.data.route });
    return Response.json({ name: "ok" });
  }
  return await real(i, o);
}) as typeof fetch;

await import("../../../supabase/functions/notify/index.ts");
await import("../../../supabase/functions/reminders/index.ts");
const [notify, reminders] = handlers;

const H = { apikey: KEY, Authorization: `Bearer ${KEY}`, "Content-Type": "application/json", Prefer: "return=representation" };
const db = async (m: string, p: string, b?: unknown) => {
  const r = await real(`${URL_}/rest/v1/${p}`, { method: m, headers: H, body: b ? JSON.stringify(b) : undefined });
  const t = await r.text();
  if (!r.ok) throw new Error(`${m} ${p}: ${t}`);
  return t ? JSON.parse(t) : [];
};
const login = async (e: string) => {
  const j = await (await real(`${URL_}/auth/v1/token?grant_type=password`, { method: "POST", headers: H, body: JSON.stringify({ email: e, password: "demo123" }) })).json();
  if (!j.access_token) throw new Error(`login ${e} gagal`);
  return { id: j.user.id as string, token: j.access_token as string };
};

async function run(): Promise<string> {
  const out: string[] = [];
  let bad = 0;
  const check = (n: string, ok: boolean, d: unknown = "") => { if (!ok) bad++; out.push(`${ok ? "OK   " : "GAGAL"} ${n}${ok ? "" : " — " + JSON.stringify(d)}`); };
  const call = async (token: string, body: unknown) => {
    sent = [];
    const r = await notify(new Request("http://x", { method: "POST", headers: { Authorization: `Bearer ${token}` }, body: JSON.stringify(body) }));
    return { status: r.status, json: await r.json() };
  };
  const remind = async (secret: string) => {
    sent = [];
    return (await reminders(new Request("http://x", { method: "POST", headers: { "x-cron-secret": secret } }))).status;
  };
  const [rani, sarah, budi, candra, admin] = await Promise.all(["rani", "sarah", "budi", "candra", "admin"].map((n) => login(`${n}@demo.id`)));
  const [kid] = await db("GET", `children?parent_id=eq.${rani.id}&select=id,name&order=created_at&limit=1`);
  const besok = (jamWib: number) => {
    const wib = new Date(Date.now() + 7 * 3600e3 + 864e5);
    return new Date(Date.UTC(wib.getUTCFullYear(), wib.getUTCMonth(), wib.getUTCDate(), jamWib - 7)).toISOString();
  };
  const appt = (id: string, jam: number, x = {}) => ({ id, child_id: kid.id, doctor_id: budi.id, scheduled_at: besok(jam), ...x });
  const note = (await db("GET", `profiles?id=eq.${candra.id}&select=str_review_note`))[0].str_review_note;
  try {
    await db("POST", "push_tokens", [{ token: "uji-rani", user_id: rani.id, platform: "android" }, { token: "uji-candra", user_id: candra.id, platform: "android" }]);
    await db("POST", "appointments", [appt("uji_a", 9, { kind: "kontrol", status: "terjadwal" }), appt("uji_b", 11, { kind: "video", status: "terjadwal" }), appt("uji_c", 13, { kind: "kontrol", status: "terjadwal" }), appt("uji_d", 15, { kind: "kontrol", status: "terjadwal" })]);
    await db("PATCH", "appointments?id=eq.uji_c", { status: "dibatalkan" });
    await db("PATCH", "appointments?id=eq.uji_d", { status: "selesai" });

    check("pengingat: kata sandi salah ditolak", await remind("salah") === 401 && sent.length === 0);
    check("pengingat: berhasil", await remind("rahasia-uji") === 200);
    const b = sent.filter((s) => s.title.startsWith("Besok") && s.body.includes("Budi"));
    check("pengingat: hanya jadwal yang masih terjadwal", b.length === 2, b);
    check("pengingat: jenis jadwal disebut dengan benar", b.some((s) => s.title === `Besok kontrol ${kid.name}` && s.body.includes("buku KIA")) && b.some((s) => s.title === `Besok video call ${kid.name}` && !s.body.includes("buku KIA")), b);
    check("pengingat: jam WIB", b.some((s) => /Pukul 09[.:]00/.test(s.body)), b);

    let r = await call(budi.token, { type: "appointment_changed", id: "uji_c" });
    check("jadwal dibatalkan → orang tua", r.status === 200 && sent[0]?.token === "uji-rani" && sent[0].title.endsWith("dibatalkan"), [r, sent]);
    r = await call(budi.token, { type: "appointment_changed", id: "uji_b" });
    check("jadwal diubah → orang tua", r.status === 200 && sent[0]?.title === `Jadwal video call ${kid.name} diubah`, [r, sent]);
    r = await call(budi.token, { type: "appointment_changed", id: "uji_d" });
    check("jadwal selesai tidak dikirim", r.status === 409 && sent.length === 0, r);
    r = await call(sarah.token, { type: "appointment_changed", id: "uji_c" });
    check("nakes lain ditolak", r.status === 403 && sent.length === 0, r);
    r = await call(budi.token, { type: "appointment", id: "uji_a" });
    check("jadwal baru → orang tua", r.status === 200 && sent[0]?.title === `Jadwal kontrol ${kid.name}`, [r, sent]);

    await db("POST", "child_recommendations", { id: "uji_r", child_id: kid.id, doctor_id: budi.id, body: "Tambah protein hewani" });
    r = await call(budi.token, { type: "recommendation", id: "uji_r" });
    check("rekomendasi gizi → orang tua", r.status === 200 && sent[0]?.token === "uji-rani" && sent[0].body.includes("protein"), [r, sent]);
    r = await call(rani.token, { type: "recommendation", id: "uji_r" });
    check("rekomendasi: bukan penulis ditolak", r.status === 403 && sent.length === 0, r);

    await db("PATCH", `profiles?id=eq.${candra.id}`, { str_review_note: "Foto buram" });
    r = await call(admin.token, { type: "str_revision", user_id: candra.id });
    check("STR perlu perbaikan → nakes", r.status === 200 && sent[0]?.token === "uji-candra" && sent[0].body === "Foto buram", [r, sent]);
    r = await call(budi.token, { type: "str_revision", user_id: candra.id });
    check("STR: selain admin ditolak", r.status === 403 && sent.length === 0, r);
  } catch (e) {
    check("berjalan tanpa galat", false, String(e));
  } finally {
    await db("DELETE", "push_tokens?token=in.(uji-rani,uji-candra)");
    await db("DELETE", "appointments?id=in.(uji_a,uji_b,uji_c,uji_d)");
    await db("DELETE", "child_recommendations?id=eq.uji_r");
    await db("PATCH", `profiles?id=eq.${candra.id}`, { str_review_note: note });
  }
  return `${out.join("\n")}\n${out.length - bad} lolos, ${bad} gagal\n`;
}

serve(async () => new Response(await run()));
