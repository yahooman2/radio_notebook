(() => {
  let connection;
  const key = 'notebook';
  const recoveryKey = 'radio-notebook-recovery-v1';
  const readRecovery = () => {
    try { return localStorage.getItem(recoveryKey); } catch { return null; }
  };
  const saveRecovery = data => {
    try { localStorage.setItem(recoveryKey, data); } catch { /* IndexedDB remains the primary copy. */ }
  };
  const open = () => {
    if (connection) return connection;
    connection = new Promise((resolve, reject) => {
      const request = indexedDB.open('radio-notebook', 1);
      request.onupgradeneeded = () => request.result.createObjectStore('documents');
      request.onsuccess = () => {
        const db = request.result;
        db.onversionchange = () => {
          db.close();
          connection = undefined;
        };
        resolve(db);
      };
      request.onerror = () => reject(request.error);
    }).catch(error => { connection = undefined; throw error; });
    return connection;
  };

  window.radioNotebookPlatform = {
    async read() {
      const db = await open();
      return new Promise((resolve, reject) => {
        const request = db.transaction('documents').objectStore('documents').get(key);
        request.onsuccess = () => {
          const primary = request.result ?? null;
          const recovery = readRecovery();
          if (primary !== null && primary !== recovery) saveRecovery(primary);
          resolve(primary ?? recovery);
        };
        request.onerror = () => reject(request.error);
      });
    },
    preview() {
      try { return localStorage.getItem('radio-notebook-v1'); } catch { return null; }
    },
    async write(data, previous) {
      const db = await open();
      return new Promise((resolve, reject) => {
        const tx = db.transaction('documents', 'readwrite');
        const store = tx.objectStore('documents');
        const request = store.get(key);
        let conflict = false;
        request.onsuccess = () => {
          if ((request.result ?? readRecovery()) !== previous) {
            conflict = true;
            tx.abort();
            return;
          }
          store.put(data, key);
        };
        tx.oncomplete = () => {
          saveRecovery(data);
          resolve(null);
        };
        tx.onabort = () => reject(conflict ? new Error('Notebook changed in another tab') : tx.error);
      });
    },
    pick() {
      return new Promise((resolve, reject) => {
        const input = document.createElement('input');
        input.type = 'file';
        input.accept = '.json,application/json';
        input.hidden = true;
        document.body.append(input);
        input.addEventListener('cancel', () => { input.remove(); resolve(null); }, {once:true});
        input.addEventListener('change', async () => {
          const file = input.files[0];
          input.remove();
          if (!file) { resolve(null); return; }
          if (file.size > 10 * 1024 * 1024) { reject(new Error('Backup exceeds 10 MiB')); return; }
          try { resolve(await file.text()); } catch (error) { reject(error); }
        }, {once:true});
        input.click();
      });
    },
    safeInset(edge) {
      if (navigator.standalone !== true && !matchMedia('(display-mode: standalone)').matches) return 0;
      const probe = document.getElementById('device-safe-area');
      if (!probe) return 0;
      const style = getComputedStyle(probe);
      return parseFloat(style.getPropertyValue(`padding-${edge}`)) || 0;
    },
    download(data) {
      const blob = new Blob([data], {type:'application/json'});
      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.href = url;
      link.download = 'radio-notebook-' + new Date().toISOString().slice(0,10) + '.json';
      document.body.append(link);
      link.click();
      link.remove();
      setTimeout(() => URL.revokeObjectURL(url), 30000);
    },
  };
})();
