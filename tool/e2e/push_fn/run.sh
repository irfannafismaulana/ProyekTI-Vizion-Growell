#!/usr/bin/env bash
# Uji fungsi notifikasi terhadap Supabase lokal (harus menyala). Pakai: bash tool/e2e/push_fn/run.sh
cd "$(dirname "$0")/../../.." || exit 1
export MSYS_NO_PATHCONV=1
KEY=$(docker exec supabase_edge_runtime_growell printenv SUPABASE_SERVICE_ROLE_KEY) || exit 1
IMG=$(docker inspect supabase_edge_runtime_growell --format '{{.Config.Image}}')
export SUPABASE_SERVICE_ROLE_KEY="$KEY"
docker rm -f growell_uji_push >/dev/null 2>&1
docker run -d --name growell_uji_push --network supabase_network_growell -p 127.0.0.1:9777:9000 \
  -e SUPABASE_URL=http://supabase_kong_growell:8000 -e SUPABASE_SERVICE_ROLE_KEY \
  -v "$(pwd -W 2>/dev/null || pwd):/app:ro" "$IMG" start --main-service /app/tool/e2e/push_fn -p 9000 >/dev/null || exit 1
for _ in $(seq 1 40); do OUT=$(curl -s -m 30 http://127.0.0.1:9777/) && [ -n "$OUT" ] && break; sleep 1; done
echo "${OUT:-GAGAL: fungsi tidak menjawab}"
[ -z "$OUT" ] && docker logs growell_uji_push 2>&1 | tail -20
docker rm -f growell_uji_push >/dev/null
grep -q ' 0 gagal' <<<"$OUT"
