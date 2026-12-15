// tools/preview/serve.js: look at the addon's screens in your own browser, outside the game.
//   node tools/preview/serve.js [port]        then open http://localhost:5174
// Pick a screen from the list, and click buttons in the window to use them (each click goes into
// the address and the addon runs again with it). Each load runs the addon afresh (Lua 5.1 in the
// smoke test's fake WoW), so edit the Lua, save, and refresh. No packages needed: just Node and Lua 5.1.
const http = require('http'), fs = require('fs'), path = require('path');
const C = require('./common');

const port = Number(process.argv[2]) || 5174;
const PAGES = [];
const OTHERS = [['main', 'Window'], ['typing', 'Typing'], ['linking', 'Linking an item'], ['gold', 'Gold goal'], ['pickcraft', 'Craft picker'], ['pickrep', 'Reputation picker'], ['categories', 'Category list'], ['chilli', 'Minimised: chilli'],
  ['overlay', 'Minimised: overlay'], ['settings', 'Settings'], ['altsme', 'This character'], ['alts', 'Every character'], ['altmenu', 'Assign a side quest'], ['altheader', 'Assign a heading'], ['altview', 'Character filter'], ['altchip', 'For chip'], ['main:classic', 'Classic'], ['main:modern', 'Modern']];

function serverUrl(kind, name) {
  if (kind === 'media') return '/media/%s.png';
  if (kind === 'font') return '/font/' + encodeURIComponent(name);
  if (kind === 'wowfont') return '/wowfont/' + encodeURIComponent(name);
}

// The screen picker above the game screen; a link starts that screen afresh (no clicks)
const bar = (screen, tall) => `<style>
#pv-bar{display:flex;gap:6px;align-items:center;flex-wrap:wrap;width:1346px;
  padding:8px 10px;background:#0c0a08;border-bottom:1px solid #4a3d33;font:12px Inter,system-ui,sans-serif;color:#ede6de}
#pv-bar a{color:#ede6de;text-decoration:none;padding:3px 7px;border:1px solid #4a3d33}
#pv-bar a.on{border-color:#e8542a;background:#3a1a10}
#pv-bar a:hover,#pv-bar a:focus-visible{border-color:#e8542a;outline:none}
#pv-bar b{color:#e8542a;margin-right:6px}
</style>
<script>document.addEventListener('DOMContentLoaded',()=>{const b=document.createElement('nav');b.id='pv-bar';b.innerHTML=${JSON.stringify(
  '<b>Spicy preview</b>' + PAGES.map(p => `<a href="/screen/page:${p}${tall ? '?tall=1' : ''}" class="${screen === 'page:' + p ? 'on' : ''}">${p}</a>`).join('')
  + OTHERS.map(([s, l]) => `<a href="/screen/${s}" class="${screen === s ? 'on' : ''}">${l}</a>`).join('')
  + `<a href="/screen/${screen}${tall ? '' : '?tall=1'}">${tall ? 'Normal height' : 'Tall (whole page)'}</a>`
  + '<span style="opacity:.7">Click buttons in the window to use them (Back undoes). Refresh after editing the Lua.</span>')};
  document.body.insertBefore(b,document.body.firstChild)})</script>`;

function send(res, code, type, body) {
  res.writeHead(code, { 'Content-Type': type, 'Cache-Control': 'no-store' });
  res.end(body);
}

http.createServer((req, res) => {
  const url = new URL(req.url, 'http://localhost');
  const parts = decodeURIComponent(url.pathname).split('/').filter(Boolean);
  try {
    if (parts.length === 0) { res.writeHead(302, { Location: '/screen/main' }); return res.end(); }
    if (parts[0] === 'screen') {
      const screen = parts.slice(1).join('/') || 'main';
      const tall = url.searchParams.get('tall') === '1';
      const clicks = (url.searchParams.get('c') || '').split(',').filter(x => /^\d+$/.test(x));
      const scene = C.buildScene(screen, tall, clicks);
      return send(res, 200, 'text/html; charset=utf-8', C.pageHtml(scene, serverUrl, bar(screen, tall), true));
    }
    if (parts[0] === 'media') {
      const rel = parts.slice(1).join('/').replace(/\.png$/, '');
      if (!/^[\w\/-]+$/.test(rel)) return send(res, 400, 'text/plain', 'bad path');
      const file = C.mediaPng(rel);
      return file ? send(res, 200, 'image/png', fs.readFileSync(file)) : send(res, 404, 'text/plain', 'not found');
    }
    if (parts[0] === 'font') {
      const name = path.basename(parts[1] || '');
      const file = path.join(C.addon, 'Media', 'Fonts', name);
      return name.endsWith('.ttf') && fs.existsSync(file) ? send(res, 200, 'font/ttf', fs.readFileSync(file)) : send(res, 404, 'text/plain', 'not found');
    }
    if (parts[0] === 'wowfont') {
      const f = C.wowFonts()[parts[1]];
      return f ? send(res, 200, 'font/ttf', fs.readFileSync(f.file)) : send(res, 404, 'text/plain', 'not found');
    }
    send(res, 404, 'text/plain', 'not found');
  } catch (e) {
    send(res, 500, 'text/plain; charset=utf-8', 'Could not draw this screen:\n\n' + (e.stderr ? e.stderr.toString() : '') + '\n' + e.message);
  }
}).listen(port, '127.0.0.1', () => {
  console.log(`Spicy Side Quests preview: http://localhost:${port}  (Ctrl+C to stop)`);
  try { console.log('Lua:', C.luaCommand()); } catch (e) { console.log(e.message); }
  const wow = C.wowFonts();
  const names = Object.keys(wow).map(k => wow[k].standIn ? k + ' (' + wow[k].standIn + ', a free look-alike)' : k);
  console.log('WoW fonts: ' + names.join(', ') + (wow.frizqt__ && wow.frizqt__.standIn
    ? ".  Put your FRIZQT__.TTF in tools\\preview\\fonts for the real one." : ''));
});
