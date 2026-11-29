const fs = require('node:fs');
const http = require('node:http');
const os = require('node:os');
const path = require('node:path');
const root = path.resolve(__dirname, '../dist');
const args = process.argv.slice(2);
const lan = args.includes('--lan');
const port = Number(args.find(arg => arg !== '--lan') ?? 4173);
const host = lan ? '0.0.0.0' : '127.0.0.1';
const types = {'.html':'text/html; charset=utf-8','.js':'application/javascript; charset=utf-8','.json':'application/json; charset=utf-8','.png':'image/png','.otf':'font/otf','.woff':'font/woff','.bin':'application/octet-stream'};
if (!fs.existsSync(path.join(root, 'index.html'))) throw new Error('先に Flutter Web をビルドしてください');
http.createServer((request, response) => {
  try {
    const url = new URL(request.url, 'http://localhost');
    const relative = decodeURIComponent(url.pathname === '/' ? '/index.html' : url.pathname).slice(1);
    const file = path.resolve(root, relative);
    if (!file.startsWith(root + path.sep)) { response.writeHead(403).end(); return; }
    const data = fs.readFileSync(file);
    response.writeHead(200, {'Content-Type':types[path.extname(file)] || 'application/octet-stream',
      'Cache-Control':'no-cache', 'X-Content-Type-Options':'nosniff'});
    response.end(data);
  } catch {
    response.writeHead(404).end();
  }
}).listen(port, host, () => {
  console.log('ラジオネタ帳: http://127.0.0.1:' + port + '/');
  if (!lan) return;

  for (const [name, addresses] of Object.entries(os.networkInterfaces())) {
    for (const {address, family, internal} of addresses) {
      if (family === 'IPv4' && !internal) {
        console.log(`同じネットワークの端末 (${name}): http://${address}:${port}/`);
      }
    }
  }
});
