// Growell — Edge Function "account" (v0.9): hak hapus akun (UU PDP).
// POST { action: "delete", confirm: "HAPUS" }  -> { deleted: true }
// Menghapus berkas pengguna di Storage, lalu akun auth. Data di tabel ikut
// terhapus berantai (profiles → anak, pengukuran, makanan, konsultasi, dst.).
import { adminClient, callerOf, cors, fail, json } from "../_shared/common.ts";

async function removeFolder(admin: ReturnType<typeof adminClient>, bucket: string, folder: string) {
  const { data } = await admin.storage.from(bucket).list(folder, { limit: 1000 });
  const paths = (data ?? []).filter((f) => f.name).map((f) => `${folder}/${f.name}`);
  if (paths.length) await admin.storage.from(bucket).remove(paths);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return fail(405, "method", "Gunakan POST.");
  const admin = adminClient();
  const me = await callerOf(req, admin);
  if (!me) return fail(401, "auth", "Silakan masuk terlebih dahulu.");
  let body: { action?: string; confirm?: string };
  try {
    body = await req.json();
  } catch {
    return fail(400, "bad_request", "Isi permintaan tidak valid.");
  }
  if (body.action !== "delete") return fail(400, "bad_request", "action harus 'delete'.");
  if (body.confirm !== "HAPUS") return fail(400, "confirm", "Ketik HAPUS untuk mengonfirmasi.");
  if (me.role === "admin") return fail(403, "admin", "Akun admin tidak dapat dihapus dari aplikasi.");

  // Berkas di Storage tidak ikut terhapus berantai; hapus lebih dulu.
  const { data: kids } = await admin.from("children").select("id").eq("parent_id", me.id);
  await removeFolder(admin, "avatars", `u/${me.id}`);
  for (const k of kids ?? []) await removeFolder(admin, "avatars", `c/${k.id}`);
  await removeFolder(admin, "str-documents", me.id);
  await removeFolder(admin, "edu-videos", me.id);

  // Foto chat: seluruh percakapan ikut terhapus, jadi foto kedua pihak dibersihkan.
  const { data: threads } = await admin.from("consult_threads").select("id, parent_id, doctor_id").or(`parent_id.eq.${me.id},doctor_id.eq.${me.id}`);
  for (const t of threads ?? []) {
    await removeFolder(admin, "chat-photos", `${t.id}/${t.parent_id}`);
    await removeFolder(admin, "chat-photos", `${t.id}/${t.doctor_id}`);
  }

  const { error } = await admin.auth.admin.deleteUser(me.id);
  if (error) return fail(500, "delete", "Akun gagal dihapus. Coba lagi nanti.");
  return json({ deleted: true });
});
