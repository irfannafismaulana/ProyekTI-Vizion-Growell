// Server statis untuk build/web. Pakai: node serve.js <folder build/web> [port]
const http = require('http');
const fs = require('fs');
const path = require('path');
const root = path.resolve(process.argv[2] || 'build/web');
// Build yang tidak lengkap (mis. cache Flutter rusak) ditolak di awal.
if (!fs.existsSync(path.join(root, 'assets/FontManifest.json'))) { console.error('Build web tidak lengkap (huruf/gambar tidak ada). Hapus build/web dan .dart_tool/flutter_build, lalu build ulang.'); process.exit(1); }
const port = +(process.argv[3] || 8095);
const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.otf': 'font/otf', '.ttf': 'font/ttf', '.css': 'text/css', '.svg': 'image/svg+xml', '.ico': 'image/x-icon', '.bin': 'application/octet-stream' };
http.createServer((req, res) => {
  let p = decodeURIComponent(req.url.split('?')[0]);
  if (p.endsWith('/')) p += 'index.html';
  let f = path.join(root, p);
  if (!f.startsWith(root) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) {
    // Berkas yang tidak ada → 404 (bukan index.html) agar build yang tidak lengkap ketahuan.
    if (path.extname(p)) { res.writeHead(404); return res.end('not found'); }
    f = path.join(root, 'index.html');
  }
  res.writeHead(200, { 'Content-Type': types[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(res);
}).listen(port, () => console.log(`serving ${root} on ${port}`));
