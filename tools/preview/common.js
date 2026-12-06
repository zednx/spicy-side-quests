// tools/preview/common.js: what the screenshot tool (render.js, shot.js) and the local server
// (serve.js) share: settings from .env, WoW's fonts, building a scene with Lua, our images as PNG,
// and the page that lays a scene out like WoW. No packages needed (Playwright only for shots).
const fs = require('fs'), path = require('path'), zlib = require('zlib'), { execFileSync } = require('child_process');

const repo = path.resolve(__dirname, '..', '..');
const addon = path.join(repo, 'SpicySideQuests');
const cache = path.join(__dirname, '.cache');

// .env (KEY=VALUE, # comments): the same file scripts/sync-local.ps1 reads
function readEnv() {
  const file = path.join(repo, '.env'), out = {};
  if (!fs.existsSync(file)) return out;
  for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    const t = line.trim();
    if (!t || t.startsWith('#')) continue;
    const eq = t.indexOf('=');
    if (eq > 0) out[t.slice(0, eq).trim()] = t.slice(eq + 1).trim().replace(/^"|"$/g, '');
  }
  return out;
}

// WoW's own fonts: tools/preview/fonts/ (yours, never committed), or a Fonts folder in the game
// (two folders up from WOW_ADDONS_DIR in .env, e.g. ..._retail_\Fonts). Else Inter stands in.
const WOW_FONTS = { frizqt__: 'WowFriz', skurri: 'WowSkurri', arialn: 'WowArialNarrow' };
function wowFonts() {
  const dirs = [path.join(__dirname, 'fonts')];
  const env = readEnv();
  if (env.WOW_ADDONS_DIR) dirs.push(path.resolve(env.WOW_ADDONS_DIR, '..', '..', 'Fonts'));
  const found = {};
  for (const dir of dirs) {
    if (!fs.existsSync(dir)) continue;
    for (const f of fs.readdirSync(dir)) {
      const base = f.toLowerCase().replace(/\.(ttf|otf)$/, '');
      if (WOW_FONTS[base] && !found[base]) found[base] = { family: WOW_FONTS[base], file: path.join(dir, f) };
    }
  }
  // no Friz Quadrata of your own: Marcellus (free, SIL OFL, in fonts-free/) is the closest look-alike
  if (!found.frizqt__) {
    const free = path.join(__dirname, 'fonts-free', 'Marcellus-Regular.ttf');
    if (fs.existsSync(free)) found.frizqt__ = { family: 'WowFriz', file: free, standIn: 'Marcellus' };
  }
  return found;
}

// Lua 5.1: LUA in the environment or .env, else lua5.1 / lua51 / lua on the PATH
function luaCommand() {
  const tries = [process.env.LUA, readEnv().LUA, 'lua5.1', 'lua51', 'lua5.1.exe', 'lua'].filter(Boolean);
  for (const cmd of tries) {
    try {
      const v = execFileSync(cmd, ['-e', 'io.write(_VERSION)'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
      if (v.trim() === 'Lua 5.1') return cmd;
    } catch (e) { /* next */ }
  }
  throw new Error('Lua 5.1 not found: install it, or set LUA=<path to lua5.1> in .env');
}

// The addon run in the smoke test's fake WoW, one screen drawn: the scene as an object
function buildScene(screen, tall, clicks) {
  fs.mkdirSync(cache, { recursive: true });
  const out = path.join(cache, 'scene-' + process.pid + '.json');
  execFileSync(luaCommand(), [path.join('tools', 'preview', 'scene.lua'), screen, out, tall ? 'tall' : 'normal',
    (clicks || []).join(',')],
    { cwd: repo, stdio: ['ignore', 'ignore', 'pipe'] });
  const scene = JSON.parse(fs.readFileSync(out, 'utf8'));
  fs.unlinkSync(out);
  return scene;
}

// Our .tga images as PNG (browsers can't show TGA): uncompressed or RLE, 24 or 32 bit
function tgaToPng(file) {
  const b = fs.readFileSync(file);
  const idLen = b[0], type = b[2], w = b.readUInt16LE(12), h = b.readUInt16LE(14), bpp = b[16] / 8, desc = b[17];
  const topDown = (desc & 0x20) !== 0;
  const px = Buffer.alloc(w * h * 4);
  let p = 18 + idLen + (b[1] ? b.readUInt16LE(5) * Math.ceil(b[7] / 8) : 0), i = 0;
  const put = (o) => { px[i] = b[o + 2]; px[i + 1] = b[o + 1]; px[i + 2] = b[o]; px[i + 3] = bpp === 4 ? b[o + 3] : 255; i += 4; };
  if (type === 2) { for (let n = 0; n < w * h; n++, p += bpp) put(p); }
  else if (type === 10) {
    while (i < px.length) {
      const c = b[p++], count = (c & 0x7f) + 1;
      if (c & 0x80) { for (let n = 0; n < count; n++) put(p); p += bpp; }
      else { for (let n = 0; n < count; n++, p += bpp) put(p); }
    }
  } else throw new Error('unsupported TGA type ' + type + ' in ' + file);
  // rows top-down, each with a filter byte
  const raw = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) {
    const src = topDown ? y : h - 1 - y;
    raw[y * (w * 4 + 1)] = 0;
    px.copy(raw, y * (w * 4 + 1) + 1, src * w * 4, (src + 1) * w * 4);
  }
  const chunk = (tag, data) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
    const td = Buffer.concat([Buffer.from(tag), data]);
    const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td) >>> 0);
    return Buffer.concat([len, td, crc]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 6; ihdr[10] = 0; ihdr[11] = 0; ihdr[12] = 0;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr),
    chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]);
}
let crcTable;
function crc32(buf) {
  if (!crcTable) {
    crcTable = new Int32Array(256);
    for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; crcTable[n] = c; }
  }
  let c = -1;
  for (let i = 0; i < buf.length; i++) c = crcTable[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return c ^ -1;
}
// A media path as the addon writes it ("icons/home") -> the .tga under Media
function mediaFile(rel) {
  const want = rel.toLowerCase();
  const find = (dir, parts) => {
    if (!parts.length) return null;
    const hit = fs.readdirSync(dir).find(f => f.toLowerCase() === parts[0] || f.toLowerCase() === parts[0] + '.tga');
    if (!hit) return null;
    const full = path.join(dir, hit);
    return parts.length === 1 ? (fs.statSync(full).isFile() ? full : null) : find(full, parts.slice(1));
  };
  return find(path.join(addon, 'Media'), want.split('/'));
}
// The PNG for a media path, made once into .cache/media
function mediaPng(rel) {
  const src = mediaFile(rel);
  if (!src) return null;
  const out = path.join(cache, 'media', rel.toLowerCase() + '.png');
  if (!fs.existsSync(out) || fs.statSync(out).mtimeMs < fs.statSync(src).mtimeMs) {
    fs.mkdirSync(path.dirname(out), { recursive: true });
    fs.writeFileSync(out, tgaToPng(src));
  }
  return out;
}

// Friz Quadrata installed on this PC comes first (the browser looks it up by name), then the file
const LOCAL_FRIZ = ['Friz Quadrata', 'Friz Quadrata TT', 'FrizQuadrata', 'Friz Quadrata Std', 'FrizQuadrataTT', 'Friz Quadrata Regular']
  .map(n => `local("${n}"),`).join('');

// The page for a scene. url(kind, name): where the page loads things from -- kind "media" (a
// path like "icons/home", PNG), "font" (an addon font file name), "wowfont" (a WOW_FONTS key)
// clickable: buttons get a clickable box that reloads the page with that click added (?c=1,2,3)
function pageHtml(scene, url, extraHead = '', clickable = false) {
  const fonts = fs.readdirSync(path.join(addon, 'Media', 'Fonts')).filter(f => f.endsWith('.ttf'));
  const wow = wowFonts();
  const faces = fonts.map(f => `@font-face{font-family:"${f.slice(0, -4)}";src:url("${url('font', f)}")}`)
    .concat(Object.entries(wow).map(([k, w]) => `@font-face{font-family:"${w.family}";src:${k === 'frizqt__' ? LOCAL_FRIZ : ''}url("${url('wowfont', k)}")}`)).join('\n');
  const families = fonts.map(f => f.slice(0, -4)).concat(Object.values(wow).map(w => w.family));
  return `<!doctype html><html><head><meta charset="utf-8"><title>Spicy Side Quests preview: ${scene.screen}</title><style>
${faces}
html,body{margin:0;padding:0;background:#141612}
#stage{position:relative;width:${scene.width}px;height:${scene.height}px;overflow:hidden;
  background:radial-gradient(ellipse at 30% 20%,#5b4a32 0%,#2b2a22 45%,#141612 100%)}
.hit{position:absolute;cursor:pointer;z-index:100000}
.hit:hover{outline:1px solid rgba(255,209,0,.55);background:rgba(255,255,255,.04)}
.o{position:absolute;box-sizing:border-box}
.t{line-height:1.15;white-space:pre-wrap;word-wrap:break-word;display:flex;flex-direction:column}
#measure{position:absolute;left:-9999px;top:0;visibility:hidden}
</style>${extraHead}</head><body><div id="stage"><div id="measure"></div></div>
<script>const SCENE=${JSON.stringify(scene)};const MEDIA_URL=${JSON.stringify(url('media', '%s'))};
const CLICKABLE=${JSON.stringify(!!clickable)};
const WOWFONTS=${JSON.stringify(Object.fromEntries(Object.entries(wow).map(([k, v]) => [k, v.family])))};</script>
<script>Promise.all(${JSON.stringify(families)}.map(f => document.fonts.load('16px "' + f + '"')))
  .catch(() => {}).then(() => (${layout.toString()})());</script></body></html>`;
}

// Runs in the page
function layout() {
  const W = SCENE.width, H = SCENE.height;
  const stage = document.getElementById('stage');
  const byId = {};
  for (const o of SCENE.objects) byId[o.id] = o;
  const isRegion = o => o.name === 'CreateTexture' || o.name === 'CreateFontString';
  const parentOf = o => o.parent != null ? byId[o.parent] : null;
  const memo = (fn) => { const m = new Map(); return o => { if (m.has(o)) return m.get(o); m.set(o, null); const v = fn(o); m.set(o, v); return v; }; };

  const scaleOf = memo(o => o.isRoot ? 1 : (isRegion(o) ? 1 : (o.scale || 1)) * (parentOf(o) ? scaleOf(parentOf(o)) : 1));
  const alphaOf = memo(o => (o.alpha == null ? 1 : o.alpha) * (parentOf(o) ? alphaOf(parentOf(o)) : 1));
  const visible = memo(o => o.isRoot ? true : (!o.hid && !!parentOf(o) && visible(parentOf(o))));
  const STRATA = ['BACKGROUND', 'LOW', 'MEDIUM', 'HIGH', 'DIALOG', 'FULLSCREEN', 'FULLSCREEN_DIALOG', 'TOOLTIP'];
  const strataOf = memo(o => o.strata || (parentOf(o) ? strataOf(parentOf(o)) : 'MEDIUM'));
  const levelOf = memo(o => isRegion(o) ? levelOf(parentOf(o)) : (o.level != null ? o.level : (parentOf(o) ? levelOf(parentOf(o)) + 1 : 0)));
  const LAYER = { BACKGROUND: 0, BORDER: 1, ARTWORK: 2, OVERLAY: 3, HIGHLIGHT: 4 };

  // Fonts
  const TEMPLATES = {
    GameFontNormal: [12, [1, 0.82, 0]], GameFontHighlight: [12, [1, 1, 1]], GameFontDisable: [12, [0.5, 0.5, 0.5]],
    GameFontNormalSmall: [10, [1, 0.82, 0]], GameFontHighlightSmall: [10, [1, 1, 1]], GameFontDisableSmall: [10, [0.5, 0.5, 0.5]],
    GameFontHighlightLarge: [16, [1, 1, 1]], GameFontNormalLarge: [16, [1, 0.82, 0]],
  };
  function fontOf(o) {
    // WoW's main font (yours, if in tools/preview/fonts), else Inter
    let size = o.fontSize, color = [1, 1, 1], family = WOWFONTS.frizqt__ ? '"WowFriz", "Inter", sans-serif' : '"Inter", sans-serif';
    const t = TEMPLATES[o.template];
    if (t && !size) { size = t[0]; color = t[1]; }
    if (o.font) {
      const p = String(o.font).replace(/\\/g, '/');
      const m = p.match(/media\/fonts\/([^\/]+)\.ttf$/i);
      const g = p.match(/^fonts\/([^\/]+)\.ttf$/i);
      if (m) family = '"' + m[1] + '", "Inter", sans-serif';
      else if (g && WOWFONTS[g[1].toLowerCase()]) family = '"' + WOWFONTS[g[1].toLowerCase()] + '", "Inter", sans-serif';
    }
    if (o.tc) color = o.tc;
    return { size: (size || 12) * scaleOf(parentOf(o) || o), color, family, flags: String(o.flags || '') };
  }
  const css = (c, a = 1) => `rgba(${Math.round(c[0] * 255)},${Math.round(c[1] * 255)},${Math.round(c[2] * 255)},${(c[3] == null ? 1 : c[3]) * a})`;

  // WoW's text codes: |cffRRGGBB...|r colours, |T path:size|t images, || a bar
  function textHtml(text, px) {
    const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
    let out = '', open = 0;
    const re = /\|c([0-9a-fA-F]{8})|\|r|\|T([^|]*)\|t|\|H[^|]*\|h|\|h|\|\||\|n/g;
    let last = 0, m;
    text = String(text);
    while ((m = re.exec(text))) {
      out += esc(text.slice(last, m.index));
      if (m[1]) { out += `<span style="color:#${m[1].slice(2)}">`; open++; }
      else if (m[0] === '|r') { if (open) { out += '</span>'; open--; } }
      else if (m[2] != null) {
        const [file, size] = m[2].split(':');
        const src = mediaUrl(file);
        const s = (Number(size) || px) * 1;
        out += src ? `<img src="${src}" style="width:${s}px;height:${s}px;vertical-align:middle">` : `<span style="display:inline-block;width:${s}px"></span>`;
      }
      else if (m[0][1] === 'H' || m[0] === '|h') { /* hyperlinks: shown as their text */ }
      else if (m[0] === '||') out += '|';
      else out += '<br>';
      last = re.lastIndex;
    }
    out += esc(text.slice(last));
    while (open--) out += '</span>';
    return out;
  }
  // Stand-ins for WoW's item icons and the gold coin (the game's own art isn't here)
  const ICON_STANDINS = [
    [/ui-goldicon/, null],
    [/inv_sword/, ['⚔', '#5a2a6e', '#2a1033']],
    [/inv_fabric/, ['🧵', '#6b5a3a', '#2f2618']],
    [/inv_potion|inv_alchemy|flask/, ['⚗', '#2d5a7a', '#10283a']],
    [/inv_misc_bag/, ['👜', '#6a4a2a', '#2e1e10']],
    [/inv_misc_note/, ['📜', '#6a5a40', '#2e2618']],
    [/inv_shoulder/, ['🛡', '#3a3a5a', '#16162a']],
    [/questionmark/, ['?', '#555', '#222']],
    [/trade_alchemy/, ['⚗', '#5a3a6a', '#22142a']],
    [/achievement_reputation/, ['⚑', '#2a4a7a', '#101c30']],
    [/inv_misc_coin/, ['🪙', '#6a5a20', '#2a2208']],
    [/inv_misc_note_04/, ['★', '#4a4a3a', '#1e1e14']],
    [/herb_dreamfoil|herb_mountainsilversage|herb_07/, ['🌿', '#2e5a2a', '#10240e']],
    [/herb_blacklotus/, ['🪷', '#3a2a4a', '#140e1e']],
    [/inv_drink/, ['🧪', '#3a5a6a', '#142228']],
  ];
  function iconSvg(p) {
    for (const [re, v] of ICON_STANDINS) {
      if (!re.test(p)) continue;
      const svg = v ? `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${v[1]}"/><stop offset="1" stop-color="${v[2]}"/></linearGradient></defs><rect width="32" height="32" rx="3" fill="url(#g)" stroke="#000" stroke-width="1.5"/><text x="16" y="23" font-size="19" text-anchor="middle" font-family="Noto Color Emoji, sans-serif" fill="#eee">${v[0]}</text></svg>`
        : `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32"><circle cx="16" cy="16" r="12" fill="#e8b830" stroke="#8a6410" stroke-width="2.5"/><circle cx="13" cy="12" r="4" fill="#fbe38a"/></svg>`;
      return 'data:image/svg+xml;utf8,' + encodeURIComponent(svg);
    }
    return null;
  }
  function mediaUrl(file) {
    const p = String(file).replace(/\\/g, '/').toLowerCase();
    const m = p.match(/interface\/addons\/spicysidequests\/media\/(.+?)(\.tga|\.blp|\.png)?$/);
    return m ? MEDIA_URL.replace('%s', m[1]) : iconSvg(p);
  }
  function styleText(el, o, f) {
    el.style.fontFamily = f.family;
    el.style.fontSize = f.size + 'px';
    el.style.color = css(f.color);
    const shadows = [];
    const w = /THICKOUTLINE/.test(f.flags) ? 1.6 : /OUTLINE/.test(f.flags) ? 1 : 0;
    if (w) for (const [dx, dy] of [[-1, -1], [1, -1], [-1, 1], [1, 1], [0, 1], [1, 0], [-1, 0], [0, -1]]) shadows.push(`${dx * w}px ${dy * w}px 0 #000`);
    if (o.so) shadows.push(`${o.so[0]}px ${-o.so[1]}px 1px rgba(0,0,0,0.8)`);
    el.style.textShadow = shadows.join(',');
  }
  const measureBox = document.getElementById('measure');
  function measure(o, widthPx) {
    const f = fontOf(o);
    const el = document.createElement('div');
    el.className = 't';
    styleText(el, o, f);
    el.style.display = 'inline-block';
    el.style.whiteSpace = widthPx ? 'pre-wrap' : 'pre';
    if (widthPx) el.style.width = widthPx + 'px';
    el.innerHTML = textHtml(o.text || '', f.size);
    measureBox.appendChild(el);
    const r = { w: el.getBoundingClientRect().width, h: el.getBoundingClientRect().height };
    measureBox.removeChild(el);
    return r;
  }

  // Where something is: { l, t, r, b } in page pixels (y down), from its anchors
  const rect = memo(o => {
    if (o.isRoot) return { l: 0, t: 0, r: W, b: H };
    const s = scaleOf(o);
    if (!o.points) {
      if (o.scrollParent != null) {
        const sp = rect(byId[o.scrollParent]);
        if (!sp) return null;
        const t = sp.t - (byId[o.scrollParent].vscroll || 0) * s;
        return { l: sp.l, t, r: sp.l + (o.w || 0) * s, b: t + (o.h || 0) * s };
      }
      return null;
    }
    let L = null, R = null, T = null, B = null, CX = null, CY = null;
    for (const p of o.points) {
      const relObj = p.rel != null ? byId[p.rel] : parentOf(o);
      if (!relObj) continue;
      const rr = rect(relObj);
      if (!rr) continue;
      const rp = p.relPoint || p.point;
      const ax = /LEFT/.test(rp) ? rr.l : /RIGHT/.test(rp) ? rr.r : (rr.l + rr.r) / 2;
      const ay = /TOP/.test(rp) ? rr.t : /BOTTOM/.test(rp) ? rr.b : (rr.t + rr.b) / 2;
      const x = ax + (p.x || 0) * s, y = ay - (p.y || 0) * s;
      // (two anchors giving the same edge or middle: the first one counts, as in WoW -- a title
      // anchored LEFT to an icon and RIGHT to its card stays level with the icon)
      if (/LEFT/.test(p.point)) { if (L == null) L = x; } else if (/RIGHT/.test(p.point)) { if (R == null) R = x; } else if (CX == null) CX = x;
      if (/TOP/.test(p.point)) { if (T == null) T = y; } else if (/BOTTOM/.test(p.point)) { if (B == null) B = y; } else if (CY == null) CY = y;
    }
    if (L == null && R == null && CX == null) return null;
    let w = (L != null && R != null) ? R - L : null, h = (T != null && B != null) ? B - T : null;
    if (o.name === 'CreateFontString') {
      if (w == null && o.wset && o.w > 0) w = o.w * s;
      const m = measure(o, o.ww === false ? null : w); // (one line when it doesn't wrap)
      if (w == null) { w = m.w + 1; o._natural = true; } // (its own width: drawn without wrapping)
      if (h == null) h = (o.hset && o.h > 0) ? o.h * s : m.h;
    }
    if (w == null) w = o.wset ? o.w * s : 0;
    if (h == null) h = o.hset ? o.h * s : 0;
    const l = L != null ? L : R != null ? R - w : CX - w / 2;
    const t = T != null ? T : B != null ? B - h : CY - h / 2;
    return { l, t, r: l + w, b: t + h };
  });

  // Clipping by ancestors that clip their children (scroll frames, the preview stage)
  const clipOf = memo(o => {
    const p = parentOf(o);
    let c = p ? clipOf(p) : null;
    if (p && p.clip) {
      const r = rect(p);
      if (r) c = c ? { l: Math.max(c.l, r.l), t: Math.max(c.t, r.t), r: Math.min(c.r, r.r), b: Math.min(c.b, r.b) } : { ...r };
    }
    return c;
  });

  function special(el, o, p) {
    // Blizzard's own textures, drawn as stand-ins
    const tint = o.vc || [1, 1, 1, 1];
    if (/white8x8/.test(p)) { el.style.background = css(tint); return true; }
    if (/cooldown\/star4/.test(p)) { el.style.background = `radial-gradient(circle, ${css([1, 1, 1, 1])} 0%, ${css(tint)} 18%, rgba(0,0,0,0) 60%)`; return true; }
    if (/lowhealth/.test(p)) { el.style.boxShadow = `inset 0 0 ${Math.max(20, (el.offsetWidth || 200) / 8)}px ${css(tint)}`; return true; }
    if (/readycheck-ready|ui-checkbox-check/.test(p)) { el.textContent = '✓'; el.style.color = /checkbox/.test(p) ? (o.vc ? css(o.vc) : '#ffd100') : '#3cdc4a';
      el.style.font = `bold ${Math.round((el.dataset.h || 16) * 0.9)}px Inter`; el.style.lineHeight = el.dataset.h + 'px'; el.style.textAlign = 'center'; return true; }
    const glyph = (ch, color, scale = 0.8) => { el.textContent = ch; el.style.color = color;
      el.style.font = `${Math.round((el.dataset.h || 14) * scale)}px Inter, sans-serif`; el.style.lineHeight = el.dataset.h + 'px';
      el.style.textAlign = 'center'; if (o.rot) el.style.transform = `rotate(${-o.rot}rad)`; return true; };
    const grey = 'rgba(220,214,206,0.85)';
    if (/ui-stopbutton/.test(p)) return glyph('✕', grey, 0.8);
    if (/ui-chaticon-minimize/.test(p)) return glyph('–', grey, 0.9);
    if (/inv_misc_gear/.test(p)) return glyph('⚙', grey, 0.9);
    if (/inv_misc_map_01/.test(p)) return glyph('📍', grey, 0.75);
    const icon = iconSvg(p);
    if (icon) { el.style.background = `center / contain no-repeat url("${icon}")`;
      if (o.desat) el.style.filter = 'grayscale(1)'; return true; }
    if (/chatframeexpandarrow/.test(p)) return glyph('▸', css(tint), 1.1);
    if (/sizegrabber/.test(p)) return glyph('◢', 'rgba(160,150,140,0.5)', 0.8);
    const raid = p.match(/ui-raidtargetingicon_(\d)/);
    if (raid) { const c = { 1: '#f3d93b', 7: '#e5332a', 8: '#eeeeee' }[raid[1]] || '#999'; el.style.background = c; el.style.borderRadius = '50%'; return true; }
    return false;
  }

  const items = [];
  for (const o of SCENE.objects) {
    if (!visible(o) || o.isRoot) continue;
    if (isRegion(o) && o.layer === 'HIGHLIGHT') continue;
    const hasLook = o.bdc || o.color || o.tex != null || o.grad || (o.text && (o.name === 'CreateFontString' || o.font));
    if (!hasLook) continue;
    const r = rect(o);
    if (!r || r.r - r.l <= 0.5 && o.name !== 'CreateFontString') continue;
    const key = STRATA.indexOf(strataOf(o)) * 1e7 + levelOf(o) * 1e3
      + (isRegion(o) ? ((LAYER[o.layer || 'ARTWORK'] + 1) * 20 + ((o.sub || 0) + 8)) : 0);
    items.push({ o, r, key });
    // a frame's own text (edit boxes, buttons) goes above its textures
    if (!isRegion(o) && o.text && o.font) items.push({ o, r, key: key + 999, textOnly: true });
  }
  items.sort((a, b) => a.key - b.key || a.o.id - b.o.id);
  let z = 1;
  for (const { o, r, textOnly } of items) {
    const el = document.createElement('div');
    el.className = 'o';
    el.style.left = r.l + 'px'; el.style.top = r.t + 'px';
    el.style.width = (r.r - r.l) + 'px'; el.style.height = (r.b - r.t) + 'px';
    el.dataset.h = Math.round(r.b - r.t);
    el.style.zIndex = z++;
    const a = alphaOf(o);
    if (a < 1) el.style.opacity = a;
    const clip = clipOf(o);
    if (clip) {
      if (r.l >= clip.r || r.r <= clip.l || r.t >= clip.b || r.b <= clip.t) continue;
      el.style.clipPath = `inset(${Math.max(0, clip.t - r.t)}px ${Math.max(0, r.r - clip.r)}px ${Math.max(0, r.b - clip.b)}px ${Math.max(0, clip.l - r.l)}px)`;
    }
    if (!isRegion(o)) {
      if (!textOnly && o.bdc) el.style.background = css(o.bdc);
      const edge = (o.backdrop && o.backdrop.edgeSize) || 0;
      if (!textOnly && edge && o.bdb) el.style.border = `${edge * scaleOf(o)}px solid ${css(o.bdb)}`;
      // A text box's own text (edit boxes), one line from the left
      if (textOnly) {
        const t = document.createElement('div');
        t.className = 't';
        styleText(t, o, fontOf(o));
        t.style.whiteSpace = 'pre'; t.style.display = 'block';
        t.style.overflow = 'hidden';
        t.style.position = 'absolute';
        const button = o.name === 'Button';
        t.style.left = (button ? 0 : 8 * scaleOf(o)) + 'px'; t.style.right = '0';
        if (button) t.style.textAlign = 'center';
        t.style.top = '50%'; t.style.transform = 'translateY(-50%)';
        t.innerHTML = textHtml(o.text, fontOf(o).size);
        el.appendChild(t);
      }
    } else if (o.name === 'CreateTexture') {
      if (o.round) el.style.borderRadius = '50%';
      if (o.blend === 'ADD') el.style.mixBlendMode = 'screen';
      if (o.grad) {
        const [orient, c1, c2] = o.grad;
        const col = c => css([c.r, c.g, c.b, c.a]);
        el.style.background = orient === 'VERTICAL' ? `linear-gradient(to top, ${col(c1)}, ${col(c2)})` : `linear-gradient(to right, ${col(c1)}, ${col(c2)})`;
      } else if (o.color) {
        const c = o.vc ? o.color.map((v, i) => i < 3 ? v * o.vc[i] : v) : o.color;
        el.style.background = css(c);
      } else if (o.tex != null) {
        const p = String(o.tex).replace(/\\/g, '/').toLowerCase();
        const url = mediaUrl(o.tex);
        if (url && o.vc && !/chilli/.test(p)) {
          // a white icon, tinted
          el.style.background = css(o.vc);
          el.style.webkitMaskImage = `url("${url}")`; el.style.webkitMaskSize = '100% 100%';
        } else if (url) {
          el.style.backgroundImage = `url("${url}")`; el.style.backgroundSize = '100% 100%';
        } else if (!special(el, o, p)) continue;
      }
    } else {
      const f = fontOf(o);
      el.classList.add('t');
      styleText(el, o, f);
      el.style.justifyContent = o.jv === 'TOP' ? 'flex-start' : o.jv === 'BOTTOM' ? 'flex-end' : 'center';
      el.style.textAlign = (o.jh || 'CENTER').toLowerCase();
      if (o.ww === false) { el.style.whiteSpace = 'pre'; el.style.overflow = 'hidden'; el.style.textOverflow = 'ellipsis'; }
      else if (o._natural) el.style.whiteSpace = 'pre';
      const inner = document.createElement('div');
      inner.innerHTML = textHtml(o.text, f.size);
      if (o.ww === false) { inner.style.overflow = 'hidden'; inner.style.textOverflow = 'ellipsis'; }
      el.appendChild(inner);
    }
    stage.appendChild(el);
  }
  // Buttons you can click (the local server): the click goes into the address, and the addon runs
  // again with it, so what happens is what the code does
  if (CLICKABLE) {
    for (const o of SCENE.objects) {
      if (!o.click || o.nomouse || !visible(o)) continue;
      const r = rect(o);
      if (!r || r.r - r.l < 4 || r.b - r.t < 4) continue;
      const clip = clipOf(o);
      const l = clip ? Math.max(r.l, clip.l) : r.l, t = clip ? Math.max(r.t, clip.t) : r.t;
      const rr = clip ? Math.min(r.r, clip.r) : r.r, b = clip ? Math.min(r.b, clip.b) : r.b;
      if (rr - l < 4 || b - t < 4) continue;
      const a = document.createElement('a');
      a.className = 'hit';
      a.style.left = l + 'px'; a.style.top = t + 'px'; a.style.width = (rr - l) + 'px'; a.style.height = (b - t) + 'px';
      a.style.zIndex = 100000 + levelOf(o) * 10 + STRATA.indexOf(strataOf(o)) * 100000;
      const u = new URL(location.href);
      const prev = u.searchParams.get('c');
      u.searchParams.set('c', (prev ? prev + ',' : '') + o.id);
      a.href = u.pathname + u.search;
      stage.appendChild(a);
    }
  }
  document.body.dataset.done = '1';
}


module.exports = { repo, addon, cache, readEnv, wowFonts, luaCommand, buildScene, mediaPng, pageHtml, WOW_FONTS };
