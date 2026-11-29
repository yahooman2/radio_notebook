const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const root = process.argv[2] ? path.resolve(process.argv[2]) : path.resolve(__dirname, '../dist');
const scope = 'https://radio.example/';
const events = new Map();
const saved = new Map();
const cachedUrls = [];
const cache = {
  async addAll(requests) {
    for (const item of requests) {
      const file = new URL(item.url).pathname.slice(1);
      // Model Pages' redirect from /index.html to / before caching.
      const redirected = file === 'index.html';
      if (redirected && item.redirect === 'error') throw new Error('Redirect disallowed');
      cachedUrls.push(item.url);
      saved.set(item.url, {
        redirected, body: fs.readFileSync(path.join(root, file || 'index.html')),
      });
    }
  },
  async match(url) { return saved.get(url); },
};
const self = {
  registration: {scope}, clients: {async claim() {}}, async skipWaiting() {},
  addEventListener(name, handler) { events.set(name, handler); },
};
const context = vm.createContext({self, URL, Request,
  caches: {async open() { return cache; }, async keys() { return []; }},
  async fetch() { throw new Error('offline'); },
  importScripts() { vm.runInContext(fs.readFileSync(path.join(root, 'shell-files.js'), 'utf8'), context); },
});
vm.runInContext(fs.readFileSync(path.join(root, 'sw.js'), 'utf8'), context);
async function run() {
  let promise;
  events.get('install')({waitUntil(value) { promise = value; }});
  await promise;
  const request = async (url, mode) => {
    let response;
    const redirect = mode === 'navigate' ? 'manual' : 'follow';
    events.get('fetch')({request:{url,mode,redirect,method:'GET'},respondWith(value) { response = value; }});
    const reply = await response;
    if (redirect === 'manual' && reply?.redirected) throw new Error('Network error: redirected cached response for manual navigation');
    return reply?.body;
  };
  const index = (await request(scope, 'navigate')).toString('utf8');
  assert.ok(cachedUrls.includes(scope));
  assert.ok(!cachedUrls.includes(scope + 'index.html'));
  assert.equal((await request(scope + 'index.html', 'navigate')).toString('utf8'), index);
  assert.ok(index.includes('ラジオネタ帳'));
  assert.match(index, /viewport-fit=cover/);
  assert.match(index, /apple-mobile-web-app-status-bar-style" content="black-translucent"/);
  assert.match(index, /env\(safe-area-inset-top/);
  assert.match(index, /@supports \(-webkit-touch-callout: none\)\s*\{[\s\S]*?input\.flt-text-editing, textarea\.flt-text-editing\s*\{\s*-webkit-clip-path: inset\(50%\);\s*clip-path: inset\(50%\);/);
  assert.match(index, /env\(safe-area-inset-left/);
  assert.match(index, /env\(safe-area-inset-right/);
  assert.doesNotMatch(index, /orientation\?\.lock|portraitWidth/);
  const manifest = JSON.parse(await request(scope + 'manifest.json', 'cors'));
  assert.equal(manifest.orientation, 'any');
  assert.deepEqual(await request(scope + 'version.json', 'navigate'), fs.readFileSync(path.join(root, 'version.json')));
  assert.equal(await request(scope + 'missing.json', 'navigate'), undefined);
  assert.deepEqual(await request(scope + 'main.dart.js?v=2','cors'), fs.readFileSync(path.join(root,'main.dart.js')));
  assert.deepEqual(await request(scope + 'notebook-platform.js','cors'), fs.readFileSync(path.join(root,'notebook-platform.js')));
  for (const asset of [
    ...manifest.icons.map(icon => icon.src),
    'assets/web/brand/radio-mark.png',
    'assets/web/brand/wordmark.png',
  ]) {
    assert.deepEqual(await request(scope + asset, 'no-cors'),
      fs.readFileSync(path.join(root, asset.split('?')[0])));
  }
  assert.deepEqual(await request(scope + 'fonts/noto-sans-jp.woff','cors'), fs.readFileSync(path.join(root,'fonts/noto-sans-jp.woff')));
  assert.deepEqual(await request(scope + 'fonts/m-plus-rounded-1c-japanese.woff2','cors'), fs.readFileSync(path.join(root,'fonts/m-plus-rounded-1c-japanese.woff2')));
  console.log('PASS: offline navigation through Pages canonical URL, application script, IndexedDB bridge, icon, and Japanese font');
}
run().catch(error => { console.error(error); process.exitCode = 1; });
