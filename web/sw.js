importScripts('./shell-files.js');

const prefix = 'radio-notebook-shell-';
const cacheName = prefix + self.radioShell.version;
const scope = self.registration.scope;
const index = new URL('./index.html', scope).href;
// Pages redirects index.html to the directory URL. A cached redirect-followed
// response cannot satisfy a navigation request with redirect mode 'manual'.
const shell = new Set(self.radioShell.files.map(file => file === 'index.html' ? scope : new URL(file, scope).href));
const version = new URL('./version.json', scope).href;

self.addEventListener('install', event => {
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName);
    const requests = Array.from(shell, url => new Request(url, {cache:'reload', redirect:'error'}));
    await cache.addAll(requests);
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    const names = await caches.keys();
    await Promise.all(names.filter(name => name.startsWith(prefix) && name !== cacheName).map(name => caches.delete(name)));
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', event => {
  const requested = new URL(event.request.url);
  if (event.request.method !== 'GET' || !requested.href.startsWith(scope)) return;
  requested.search = '';
  if (requested.href === version) {
    event.respondWith(fetch(event.request).catch(async error => {
      const cache = await caches.open(cacheName);
      const savedVersion = await cache.match(version);
      if (savedVersion) return savedVersion;
      throw error;
    }));
    return;
  }
  if (event.request.mode === 'navigate' && (requested.href === scope || requested.href === index)) {
    event.respondWith((async () => {
      const cache = await caches.open(cacheName);
      return (await cache.match(scope)) ?? fetch(event.request);
    })());
    return;
  }
  if (!shell.has(requested.href)) return;
  event.respondWith((async () => {
    const cache = await caches.open(cacheName);
    return (await cache.match(requested.href)) ?? fetch(event.request);
  })());
});
