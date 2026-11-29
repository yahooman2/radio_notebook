const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const dist = path.resolve(__dirname, '../dist');
const output = path.resolve(process.argv[2] || 'radio-notebook-preview.html');
const mime = {'.json':'application/json','.bin':'application/octet-stream','.otf':'font/otf','.frag':'application/octet-stream','.png':'image/png'};
const read = name => fs.readFileSync(path.join(dist, name));
const assets = [
  'assets/AssetManifest.bin', 'assets/AssetManifest.json', 'assets/FontManifest.json',
  'assets/fonts/MaterialIcons-Regular.otf',
  'assets/web/brand/radio-mark.png', 'assets/web/brand/wordmark.png',
];
const resources = Object.fromEntries(assets.filter(name => fs.existsSync(path.join(dist,name)))
  .map(name => [name, 'data:' + mime[path.extname(name)] + ';base64,' + read(name).toString('base64')]));
const program = read('main.dart.js');
const inline = `
  ${read('notebook-platform.js').toString('utf8')}
  const resources = ${JSON.stringify(resources)};
  const originalFetch = window.fetch.bind(window);
  window.fetch = (input, options) => {
    const raw = input instanceof Request ? input.url : String(input);
    const url = new URL(raw, document.baseURI);
    const key = url.pathname.slice(url.pathname.lastIndexOf('/assets/') + 1);
    return originalFetch(resources[key] || input, options);
  };
  const bytes = Uint8Array.from(atob('${program.toString('base64')}'), char => char.charCodeAt(0));
  const appUrl = URL.createObjectURL(new Blob([bytes], {type:'text/javascript'}));
  ${read('flutter.js').toString('utf8')}
  _flutter.buildConfig = {builds:[{compileTarget:'dart2js',renderer:'html',mainJsPath:appUrl}]};
  _flutter.loader.load({onEntrypointLoaded: startNotebook});
`;
new vm.Script(inline);
const html = read('index.html').toString('utf8')
  .replace('fonts/noto-sans-jp.woff', () =>
    'data:font/woff;base64,' + read('fonts/noto-sans-jp.woff').toString('base64'))
  .replace(/<base href="[^"]*">/, '<base href="./">')
  .replace(/^\s*<link rel="(?:manifest|icon|apple-touch-icon)"[^>]*>/gm, '')
  .replace(/^\s*<script src="(?:notebook-platform\.js|register-worker\.js)"[^>]*><\/script>/gm, '')
  .replace('<script src="flutter_bootstrap.js" async></script>', () => '<script>' + inline + '</script>');
if (!html.includes('radioNotebookPlatform') || html.includes('src="flutter_bootstrap.js"')) throw new Error('Preview was not embedded');
fs.writeFileSync(output, html);
console.log('Single-file desktop preview: ' + output);
