const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');

const root = path.resolve(__dirname, '..');
const from = path.resolve(process.argv[2] || path.join(root, 'build/web'));
const destination = path.resolve(process.argv[3] || path.join(root, 'dist'));

function listFiles(directory, folder = '') {
  return fs.readdirSync(path.join(directory, folder), {withFileTypes:true}).flatMap(item => {
    const relative = path.posix.join(folder, item.name);
    return item.isDirectory() ? listFiles(directory, relative) : [relative];
  });
}

const files = listFiles(from).filter(name => !name.startsWith('canvaskit/') &&
  !name.startsWith('.') && !/\.(deps|log|map)$/.test(name) && name !== 'flutter_service_worker.js' && name !== 'shell-files.js');
for (const file of ['index.html','main.dart.js','flutter_bootstrap.js','notebook-platform.js','sw.js']) {
  if (!files.includes(file)) throw new Error('Missing web output: ' + file);
}
if (from === destination) throw new Error('Use a different output directory');
fs.mkdirSync(destination, {recursive:true});
const hash = crypto.createHash('sha256');
for (const name of files.sort()) {
  const bytes = fs.readFileSync(path.join(from, name));
  const output = path.join(destination, name);
  fs.mkdirSync(path.dirname(output), {recursive:true});
  fs.writeFileSync(output, bytes);
  hash.update(name).update('\0').update(bytes);
}
const version = hash.digest('hex').slice(0,20);
fs.writeFileSync(path.join(destination,'shell-files.js'),
  'self.radioShell = ' + JSON.stringify({version, files:files.filter(name => name !== 'sw.js')}) + ';\n');
console.log('Static web app: ' + destination + ' (' + files.length + ' files, revision ' + version + ')');
