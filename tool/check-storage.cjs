const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const script = fs.readFileSync(path.resolve(__dirname, '../web/notebook-platform.js'), 'utf8');
const documentStore = new Map();
const mirror = new Map();
const localStorage = {
  getItem: key => mirror.get(key) ?? null,
  setItem: (key, value) => mirror.set(key, value),
};
let rejectWrites = false;
const db = {
  transaction(store, mode) {
    assert.equal(store, 'documents');
    const tx = {
      abort() { this.onabort(); },
      objectStore() {
        return {
          get(key) {
            const request = {};
            queueMicrotask(() => {
              request.result = documentStore.get(key);
              request.onsuccess();
            });
            return request;
          },
          put(value, key) {
            assert.equal(mode, 'readwrite');
            queueMicrotask(() => {
              if (rejectWrites) {
                tx.error = new Error('Storage write failed');
                tx.onabort();
              } else {
                documentStore.set(key, value);
                tx.oncomplete();
              }
            });
          },
        };
      },
    };
    return tx;
  },
};
const indexedDB = {
  open(name, version) {
    assert.equal(name, 'radio-notebook');
    assert.equal(version, 1);
    const request = {result: db};
    queueMicrotask(() => request.onsuccess());
    return request;
  },
};
function openApp({window = {}, ...browser} = {}) {
  vm.runInNewContext(script, {window, localStorage, indexedDB, ...browser});
  return window.radioNotebookPlatform;
}

async function run() {
  const old = '{"memos":["前の版で保存した記録"]}';
  const next = '{"memos":["前の版で保存した記録","更新後の記録"]}';
  documentStore.set('notebook', old);
  assert.equal(await openApp().read(), old);
  assert.equal(mirror.get('radio-notebook-recovery-v1'), old);

  const app = openApp();
  await assert.rejects(app.write(next, null), /changed in another tab/);
  assert.equal(await app.read(), old);
  rejectWrites = true;
  await assert.rejects(app.write(next, old), /Storage write failed/);
  assert.equal(mirror.get('radio-notebook-recovery-v1'), old);
  rejectWrites = false;

  documentStore.clear();
  assert.equal(await openApp().read(), old);
  await app.write(next, old);
  assert.equal(documentStore.get('notebook'), next);
  documentStore.clear();
  assert.equal(await openApp().read(), next);
  assert.equal(await openApp().read(), next);

  documentStore.set('notebook', '{"memos":[]}');
  assert.equal(await openApp().read(), '{"memos":[]}');
  console.log('PASS: existing IndexedDB data, recovery copy, write failure and stale-write protection');

  const edges = {'padding-top': '59px', 'padding-left': '0px',
    'padding-right': '0px', 'padding-bottom': '34px'};
  const listeners = new Map();
  let measure;
  let queued;
  const browser = openApp({
    window: {
      addEventListener: (name, callback) => listeners.set(name, callback),
      removeEventListener: name => listeners.delete(name),
    },
    document: {getElementById: () => ({})},
    getComputedStyle: () => ({getPropertyValue: name => edges[name]}),
    ResizeObserver: class {
      constructor(callback) { measure = callback; }
      observe(probe, options) { assert.equal(options.box, 'border-box'); }
      disconnect() { measure = null; }
    },
    requestAnimationFrame: callback => { queued = callback; return 1; },
    cancelAnimationFrame: () => { queued = null; },
  });
  const observed = [];
  const stop = browser.watchSafeArea((...insets) => observed.push(insets));
  Object.assign(edges, {'padding-top': '0px', 'padding-left': '47px',
    'padding-right': '43px', 'padding-bottom': '21px'});
  measure();
  listeners.get('resize')();
  queued();
  listeners.get('pageshow')();
  queued();
  assert.deepEqual(observed, [[59, 0, 34, 0], [0, 43, 21, 47]]);
  stop();
  assert.equal(measure, null);
  assert.equal(listeners.size, 0);
  console.log('PASS: four safe-area edges, rotation, resume, and observer cleanup');
}

run().catch(error => { console.error(error); process.exitCode = 1; });
