// Renders all Factum App Store assets using real simulator screenshots + Noto fonts.
// Usage: node scripts/render_store_assets.js <repo> <ci-shots-dir> <outdir> [--only en-US,ja,ar] [--skip-search]
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const args = process.argv.slice(2);
const REPO = path.resolve(args[0]);
const SHOTS = path.resolve(args[1]);
const OUT = path.resolve(args[2]);
let onlyLocales = null;
let skipSearch = false;
let onlyParts = null;
for (let i = 3; i < args.length; i++) {
  if (args[i] === '--only' && args[i + 1]) {
    onlyLocales = args[++i].split(',').map(s => s.trim()).filter(Boolean);
  } else if (args[i] === '--skip-search') {
    skipSearch = true;
  } else if (args[i] === '--parts' && args[i + 1]) {
    onlyParts = new Set(args[++i].split(',').map(s => s.trim()));
  }
}
const want = p => !onlyParts || onlyParts.has(p);

const LIME = '#C6FF3D';
const INK = '#050E14';
const W = 1320;
const H = 2868;

// The 50 App Store Connect locales mapped to STORE/<stem>.md
const ALL_ASC_LOCALES = [
  'en-US', 'en-GB', 'en-CA', 'en-AU',
  'ja', 'ko', 'de', 'fr-FR', 'fr-CA', 'it',
  'es-ES', 'es-MX', 'pt-BR', 'pt-PT',
  'nl', 'sv', 'no', 'da', 'fi',
  'zh-Hant', 'zh-Hans', 'ar', 'ca', 'hr',
  'cs', 'el', 'he', 'hi', 'hu', 'id',
  'ms', 'pl', 'ro', 'ru', 'sk', 'th', 'tr', 'uk', 'vi',
  // Added by App Store Connect in March 2026. The API codes carry a region, such as pa-IN.
  'bn', 'gu', 'kn', 'ml', 'mr', 'or', 'pa', 'sl', 'ta', 'te', 'ur',
];

function dataUrl(filePath) {
  const ext = path.extname(filePath).toLowerCase();
  const mime = ext === '.png' ? 'image/png' : ext === '.svg' ? 'image/svg+xml' : 'image/jpeg';
  return `data:${mime};base64,${fs.readFileSync(filePath).toString('base64')}`;
}

function fontStackFor(lang) {
  const cjk =
    lang === 'ja' ? "'Noto Sans CJK JP','Noto Sans JP',"
    : lang === 'ko' ? "'Noto Sans CJK KR','Noto Sans KR',"
    : lang === 'zh-Hant' ? "'Noto Sans CJK TC','Noto Sans TC','Noto Sans CJK HK',"
    : lang === 'zh-Hans' ? "'Noto Sans CJK SC','Noto Sans SC',"
    : '';
  const indic =
    lang === 'hi' || lang === 'mr' ? "'Noto Sans Devanagari',"
    : lang === 'pa' ? "'Noto Sans Gurmukhi',"
    : lang === 'bn' ? "'Noto Sans Bengali',"
    : lang === 'gu' ? "'Noto Sans Gujarati',"
    : lang === 'or' ? "'Factum Odia','Noto Sans Oriya',"
    : lang === 'ta' ? "'Noto Sans Tamil',"
    : lang === 'te' ? "'Noto Sans Telugu',"
    : lang === 'kn' ? "'Noto Sans Kannada',"
    : lang === 'ml' ? "'Noto Sans Malayalam',"
    : '';
  const rtl =
    lang === 'ar' ? "'Noto Sans Arabic','Noto Kufi Arabic',"
    : lang === 'he' ? "'Noto Sans Hebrew',"
    : lang === 'ur' ? "'Noto Nastaliq Urdu','Noto Sans Arabic',"
    : '';
  const thai = lang === 'th' ? "'Noto Sans Thai','Noto Looped Thai'," : '';
  return `${rtl}${indic}${thai}${cjk}Ar,'Noto Sans',sans-serif`;
}

function isComplexScript(lang) {
  return /^(ar|he|ur|hi|bn|pa|gu|or|ta|te|kn|ml|mr|th|ja|ko|zh)/.test(lang);
}

function isRtl(lang) {
  return /^(ar|he|ur)/.test(lang);
}

function readHeadlines(stem) {
  const md = fs.readFileSync(path.join(REPO, 'STORE', `${stem}.md`), 'utf8');
  const sec = md.split('## Screenshot headlines')[1] || '';
  const out = [];
  for (let i = 1; i <= 3; i++) {
    const m = sec.match(new RegExp(`^${i}\\.\\s*(.+)$`, 'm'));
    out.push(m ? m[1].trim() : '');
  }
  return out;
}

function highlightLastPhrase(text, lang) {
  const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  // Highlight the final 2 words on spaced scripts for punchy visual contrast.
  if (/^(ja|zh|th)/.test(lang)) return esc(text);
  const parts = text.split(/\s+/);
  if (parts.length <= 2) return `<span class="lime">${esc(text)}</span>`;
  const cut = parts.length >= 6 ? 2 : 1;
  const lead = parts.slice(0, -cut).join(' ');
  const tail = parts.slice(-cut).join(' ');
  return `${esc(lead)} <span class="lime">${esc(tail)}</span>`;
}

// The Odia font that ships with Ubuntu draws vowel signs under the wrong letters.
const odiaB64 = fs.readFileSync(path.join(REPO, 'brief/fonts/NotoSansOriya-900.woff2')).toString('base64');
const odiaFace = `@font-face{font-family:'Factum Odia';src:url(data:font/woff2;base64,${odiaB64}) format('woff2');font-weight:100 900}`;
const archivoB64 = fs.readFileSync(path.join(REPO, 'brief/fonts/Archivo-Variable.ttf')).toString('base64');
const markUrl = dataUrl(path.join(REPO, 'brief/logo/logo/mark-on-dark.png'));
const logoDarkUrl = dataUrl(path.join(REPO, 'brief/logo/logo/logo-on-dark.png'));

const shotCache = {};
function shotUrl(name) {
  if (!shotCache[name]) {
    shotCache[name] = dataUrl(path.join(SHOTS, name));
  }
  return shotCache[name];
}

const photoCache = {};
function photoUrl(name) {
  if (!photoCache[name]) {
    photoCache[name] = dataUrl(path.join(REPO, 'brief/photos', name));
  }
  return photoCache[name];
}

function framedShotHtml(lang, bgFile, bgPos, headlineHtml, shotFile) {
  const fam = fontStackFor(lang);
  const rtl = isRtl(lang);
  const complex = isComplexScript(lang);
  const useArchivo = !complex && !/^(el|ru|uk|cs|sk|pl|hu|ro|hr|tr|vi|da|fi|no|sv)/.test(lang);
  const finalFam = useArchivo ? `Ar,${fam}` : fam;
  const ls = complex ? '0' : '-0.025em';
  const lh = lang === 'ur' ? '1.75' : /^(ar|he|ur|hi|bn|pa|gu|or|ta|te|kn|ml|mr|th)/.test(lang) ? '1.22' : /^(ja|zh|ko)/.test(lang) ? '1.16' : '1.05';

  return `<!doctype html><html lang="${lang}"><meta charset="utf-8"><style>
    ${odiaFace}
    @font-face{font-family:Ar;src:url(data:font/ttf;base64,${archivoB64}) format('truetype');font-weight:100 900;font-stretch:62% 125%}
    *{box-sizing:border-box;margin:0}
    body{width:${W}px;height:${H}px;overflow:hidden;position:relative;background:${INK};font-family:${finalFam};color:#fff;-webkit-font-smoothing:antialiased}
    .bg{position:absolute;inset:0;background-image:url(${photoUrl(bgFile)});background-size:cover;background-position:${bgPos};filter:blur(18px) brightness(.42) saturate(1.1);transform:scale(1.06)}
    .veil{position:absolute;inset:0;background:linear-gradient(180deg,rgba(5,14,20,.96) 0%,rgba(5,14,20,.88) 22%,rgba(5,14,20,.45) 55%,rgba(5,14,20,.94) 100%)}
    .accent{position:absolute;left:96px;top:116px;width:92px;height:10px;border-radius:5px;background:${LIME};${rtl ? 'left:auto;right:96px;' : ''}}
    .hl-wrap{position:absolute;left:96px;right:96px;top:152px;height:390px;display:flex;align-items:flex-start;direction:${rtl ? 'rtl' : 'ltr'}}
    .hl{font-size:122px;font-weight:900;font-stretch:108%;line-height:${lh};letter-spacing:${ls};text-align:${rtl ? 'right' : 'left'};text-wrap:balance;width:100%;word-break:${/^ja/.test(lang) ? 'auto-phrase' : /^ko/.test(lang) ? 'keep-all' : 'normal'}}
    .lime{color:${LIME}}
    .phone{position:absolute;left:156px;top:592px;width:1008px;height:2174px;border-radius:132px;background:#090b0f;padding:24px;box-shadow:0 50px 140px rgba(0,0,0,.78),0 0 0 4px rgba(255,255,255,.18),0 0 90px rgba(198,255,61,.08)}
    .screen{width:100%;height:100%;border-radius:108px;overflow:hidden;background:#000}
    .screen img{width:100%;height:100%;object-fit:cover;object-position:top center;display:block}
  </style><body>
    <div class="bg"></div>
    <div class="veil"></div>
    <div class="accent"></div>
    <div class="hl-wrap"><div class="hl" id="hl">${headlineHtml}</div></div>
    <div class="phone"><div class="screen"><img src="${shotUrl(shotFile)}" /></div></div>
    <script>
      window.fit = async () => {
        await document.fonts.ready;
        const el = document.getElementById('hl');
        let sz = 122;
        while (sz > 60 && (el.scrollHeight > 395 || el.scrollWidth > el.clientWidth)) {
          sz -= 4;
          el.style.fontSize = sz + 'px';
        }
      };
    </script>
  </body></html>`;
}

function headerHtml() {
  const mkPhone = (shot, left, top, w, rot, z) =>
    `<div style="position:absolute;left:${left}px;top:${top}px;width:${w}px;border-radius:${Math.round(w*0.135)}px;background:#07090d;padding:${Math.round(w*0.022)}px;transform:rotate(${rot}deg);box-shadow:0 40px 120px rgba(0,0,0,.75),0 0 0 3px rgba(255,255,255,.18);z-index:${z}"><img src="${shotUrl(shot)}" style="width:100%;display:block;border-radius:${Math.round(w*0.112)}px"></div>`;

  return `<!doctype html><html><meta charset="utf-8"><style>
    ${odiaFace}
    @font-face{font-family:Ar;src:url(data:font/ttf;base64,${archivoB64}) format('truetype');font-weight:100 900;font-stretch:62% 125%}
    *{box-sizing:border-box;margin:0}
    body{width:3840px;height:1646px;overflow:hidden;position:relative;background:${INK};font-family:Ar,'Noto Sans',sans-serif;color:#fff;-webkit-font-smoothing:antialiased}
    .bg{position:absolute;inset:0;background:url(${photoUrl('long-bridge.jpg')}) center 58%/cover;filter:saturate(.9) brightness(.55)}
    .vig{position:absolute;inset:0;background:radial-gradient(ellipse 1650px 920px at 50% 50%,rgba(5,14,20,.94),rgba(5,14,20,.45))}
    .center{position:absolute;left:1097px;top:493px;width:1646px;height:661px;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;z-index:10}
    .mark{height:170px;width:auto;margin-bottom:28px;filter:drop-shadow(0 8px 30px rgba(198,255,61,.25))}
    h1{font-size:108px;font-weight:900;font-stretch:112%;line-height:1.05;letter-spacing:-.025em;text-wrap:balance}
    .sub{font-size:122px;font-weight:900;font-stretch:112%;line-height:1.04;letter-spacing:-.03em;color:${LIME};margin-top:8px}
    .chips{margin-top:26px;font-size:40px;font-weight:650;color:rgba(255,255,255,.82);letter-spacing:.01em}
  </style><body>
    <div class="bg"></div><div class="vig"></div>
    ${mkPhone('en-default-08-today.png', 160, 210, 560, -8, 4)}
    ${mkPhone('en-default-51-collection.png', 610, 560, 410, -3, 3)}
    ${mkPhone('en-default-42-so-close-1.png', 3110, 190, 560, 8, 4)}
    ${mkPhone('en-default-45-finish.png', 2810, 540, 410, 3, 3)}
    <div class="center">
      <img class="mark" src="${markUrl}">
      <h1>You did something great today.</h1>
      <div class="sub">Factum tells you what.</div>
      <div class="chips">Steps · GPS Runs · Stairs · Real-World Feats</div>
    </div>
  </body></html>`;
}

function searchFilmHtml(shotCfg, text, lang) {
  const fam = fontStackFor(lang);
  const rtl = isRtl(lang);
  const complex = isComplexScript(lang);
  const useArchivo = !complex && !/^(el|ru|uk|cs|sk|pl|hu|ro|hr|tr|vi|da|fi|no|sv)/.test(lang);
  const finalFam = useArchivo ? `Ar,${fam}` : fam;
  const ls = complex ? '0' : '-.022em';
  const lh = lang === 'ur' ? '1.7' : /^(ar|he|ur|hi|bn|pa|gu|or|ta|te|kn|ml|mr|th)/.test(lang) ? '1.24' : '1.08';

  return `<!doctype html><html lang="${lang}"><meta charset="utf-8"><style>
    ${odiaFace}
    @font-face{font-family:Ar;src:url(data:font/ttf;base64,${archivoB64}) format('truetype');font-weight:100 900;font-stretch:62% 125%}
    body{margin:0;width:3840px;height:2560px;overflow:hidden;background:#000}canvas{display:block}
    #t{position:absolute;${rtl ? 'right:880px;left:auto;' : 'left:880px;'}bottom:855px;width:1360px;font-family:${finalFam};font-weight:850;font-stretch:110%;font-size:184px;line-height:${lh};letter-spacing:${ls};color:#fff4e2;text-wrap:balance;word-break:${/^ja/.test(lang) ? 'auto-phrase' : 'normal'};text-shadow:0 0 40px rgba(255,190,110,.28),0 4px 30px rgba(0,0,0,.85);direction:${rtl ? 'rtl' : 'ltr'};text-align:${rtl ? 'right' : 'left'}}
    #r{position:absolute;${rtl ? 'right:886px' : 'left:886px'};bottom:780px;width:220px;height:14px;background:${LIME};border-radius:7px}
  </style>
  <canvas id="c" width="3840" height="2560"></canvas>
  <img src="${logoDarkUrl}" style="position:absolute;${rtl ? 'right:868px' : 'left:868px'};top:790px;height:185px;filter:drop-shadow(0 4px 26px rgba(0,0,0,.85))">
  <div id="t"></div><div id="r"></div>
  <script>
    window.go = async () => {
      const W=3840,H=2560,c=document.getElementById('c').getContext('2d');
      const im=new Image();im.src=${JSON.stringify(photoUrl(shotCfg.file))};await im.decode();
      const s=Math.max(W/im.width,H/im.height)*${shotCfg.z},w=im.width*s,h=im.height*s,x=(W-w)/2+${shotCfg.dx},y=(H-h)*${shotCfg.pos};
      const draw=(dx=0,dy=0,z=1)=>c.drawImage(im,x+dx-(w*(z-1))/2,y+dy-(h*(z-1))/2,w*z,h*z);
      c.filter='contrast(1.12) brightness(.9) saturate(.9) blur(1.5px)';draw();
      for(let i=1;i<=9;i++){c.globalAlpha=.16*(1-i/11);draw(i*7,i*16)}
      for(let i=1;i<=6;i++){c.globalAlpha=.07;draw(0,0,1+i*.006)}
      c.globalAlpha=.55;c.filter='contrast(1.12) brightness(.9) saturate(.9)';draw();
      c.globalCompositeOperation='darken';for(let i=1;i<=12;i++){c.globalAlpha=.17*(1-i/14);draw(-i*14,i*4)}c.globalCompositeOperation='source-over';
      c.globalAlpha=.55;c.globalCompositeOperation='screen';c.filter='brightness(.62) contrast(2.4) blur(48px) sepia(1) saturate(3) hue-rotate(-14deg)';draw();
      c.filter='none';c.globalAlpha=1;
      c.globalCompositeOperation='screen';c.fillStyle='rgb(4,26,34)';c.fillRect(0,0,W,H);
      c.globalCompositeOperation='multiply';let g=c.createLinearGradient(0,0,W,H);g.addColorStop(0,'#cfe6ea');g.addColorStop(.55,'#ffe4bc');g.addColorStop(1,'#e8c9a4');c.fillStyle=g;c.fillRect(0,0,W,H);
      c.globalCompositeOperation='source-over';
      g=c.createRadialGradient(1500,1500,150,1500,1500,1550);g.addColorStop(0,'rgba(2,9,13,.76)');g.addColorStop(1,'rgba(2,9,13,0)');c.fillStyle=g;c.fillRect(0,0,W,H);
      g=c.createRadialGradient(W/2,H/2,H*.45,W/2,H/2,W*.62);g.addColorStop(0,'rgba(0,0,0,0)');g.addColorStop(1,'rgba(0,0,0,.66)');c.fillStyle=g;c.fillRect(0,0,W,H);
      c.globalCompositeOperation='screen';g=c.createRadialGradient(W*1.02,H*.28,0,W*1.02,H*.28,1100);g.addColorStop(0,'rgba(255,110,40,.42)');g.addColorStop(1,'rgba(255,110,40,0)');c.fillStyle=g;c.fillRect(0,0,W,H);
      let seed=35;const rnd=()=>(seed=(seed*16807)%2147483647)/2147483647;
      const n=document.createElement('canvas');n.width=W/2.4|0;n.height=H/2.4|0;const nc=n.getContext('2d'),d=nc.createImageData(n.width,n.height);
      for(let i=0;i<d.data.length;i+=4){const v=128+(rnd()+rnd()+rnd()-1.5)*92;d.data[i]=d.data[i+1]=d.data[i+2]=v;d.data[i+3]=255}nc.putImageData(d,0,0);
      c.globalCompositeOperation='overlay';c.globalAlpha=.55;c.drawImage(n,0,0,W,H);c.globalAlpha=1;c.globalCompositeOperation='source-over';
      const t=document.getElementById('t');t.textContent=${JSON.stringify(text)};
      await document.fonts.ready;
      let f=184;while(f>88&&(t.offsetHeight>640||t.scrollWidth>t.clientWidth)){f-=6;t.style.fontSize=f+'px'}
    };
  </script></html>`;
}

function iaeCardHtml() {
  // 1920x1080 (16:9). Keep visual hero in upper 62% so Apple's bottom text overlay never covers it.
  return `<!doctype html><html><meta charset="utf-8"><style>
    ${odiaFace}
    @font-face{font-family:Ar;src:url(data:font/ttf;base64,${archivoB64}) format('truetype');font-weight:100 900;font-stretch:62% 125%}
    *{box-sizing:border-box;margin:0}
    body{width:1920px;height:1080px;overflow:hidden;position:relative;background:${INK};font-family:Ar,'Noto Sans',sans-serif;color:#fff}
    .bg{position:absolute;inset:0;background:url(${photoUrl('stone-arch.jpg')}) center 42%/cover;filter:brightness(.72) contrast(1.08)}
    .vig{position:absolute;inset:0;background:linear-gradient(180deg,rgba(5,14,20,.65) 0%,rgba(5,14,20,.25) 45%,rgba(5,14,20,.96) 86%,${INK} 100%)}
    .left{position:absolute;left:110px;top:92px;width:960px;z-index:5}
    .pill{display:inline-block;padding:12px 26px;border-radius:99px;background:${LIME};color:${INK};font-weight:900;font-size:28px;letter-spacing:.06em;text-transform:uppercase;margin-bottom:28px}
    .t{font-size:108px;font-weight:900;line-height:.98;letter-spacing:-.03em;text-shadow:0 8px 36px rgba(0,0,0,.65)}
    .ring{position:absolute;right:150px;top:70px;width:360px;border-radius:52px;background:#090b0f;padding:10px;transform:rotate(5deg);box-shadow:0 36px 90px rgba(0,0,0,.78),0 0 0 3px rgba(255,255,255,.2)}
    .ring img{width:100%;display:block;border-radius:42px}
  </style><body>
    <div class="bg"></div><div class="vig"></div>
    <div class="left">
      <div class="pill">January · Factum</div>
      <div class="t">Find Your<br><span style="color:${LIME}">First Feat</span></div>
    </div>
    <div class="ring"><img src="${shotUrl('en-default-08-today.png')}"></div>
  </body></html>`;
}

function iaeDetailHtml() {
  // 1080x1920 (9:16). Keep visual hero in upper 62% so Apple's bottom text overlay never covers it.
  return `<!doctype html><html><meta charset="utf-8"><style>
    ${odiaFace}
    @font-face{font-family:Ar;src:url(data:font/ttf;base64,${archivoB64}) format('truetype');font-weight:100 900;font-stretch:62% 125%}
    *{box-sizing:border-box;margin:0}
    body{width:1080px;height:1920px;overflow:hidden;position:relative;background:${INK};font-family:Ar,'Noto Sans',sans-serif;color:#fff;text-align:center}
    .bg{position:absolute;inset:0;background:url(${photoUrl('stone-arch.jpg')}) center 35%/cover;filter:blur(10px) brightness(.45)}
    .vig{position:absolute;inset:0;background:linear-gradient(180deg,rgba(5,14,20,.88) 0%,rgba(5,14,20,.38) 45%,rgba(5,14,20,.96) 72%,${INK} 100%)}
    .top{position:absolute;left:70px;right:70px;top:96px;z-index:5}
    .mark{height:96px;margin-bottom:26px}
    .t{font-size:88px;font-weight:900;line-height:1.0;letter-spacing:-.03em}
    .phone{position:absolute;left:295px;top:430px;width:490px;border-radius:64px;background:#090b0f;padding:12px;box-shadow:0 40px 100px rgba(0,0,0,.8),0 0 0 3px rgba(255,255,255,.2);z-index:4}
    .phone img{width:100%;display:block;border-radius:52px}
  </style><body>
    <div class="bg"></div><div class="vig"></div>
    <div class="top">
      <img class="mark" src="${markUrl}">
      <div class="t">Find Your <span style="color:${LIME}">First Feat</span></div>
    </div>
    <div class="phone"><img src="${shotUrl('en-default-08-today.png')}"></div>
  </body></html>`;
}

async function renderHtml(page, html, w, h, outPath, afterFn = null) {
  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  await page.setViewportSize({ width: w, height: h });
  const tmp = path.join(OUT, '.tmp.html');
  fs.writeFileSync(tmp, html);
  await page.goto('file://' + tmp);
  if (afterFn) {
    await page.evaluate(afterFn);
  } else {
    await page.evaluate(async () => {
      await document.fonts.ready;
      await Promise.all([...document.images].map(i => i.decode().catch(() => {})));
    });
  }
  await page.waitForTimeout(80);
  await page.screenshot({ path: outPath, type: 'jpeg', quality: 92 });
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const br = await chromium.launch({
    args: ['--no-sandbox', '--disable-setuid-sandbox', '--disable-dev-shm-usage'],
  });
  const page = await br.newPage();
  const locales = onlyLocales || ALL_ASC_LOCALES;
  let rendered = 0;

  if (want('watch')) {
    // Convert 23-watch.jpg cleanly (exact 416x496 already)
    fs.mkdirSync(path.join(OUT, 'watch'), { recursive: true });
    fs.copyFileSync(path.join(REPO, 'screenshots/23-watch.jpg'), path.join(OUT, 'watch/watch-416x496.jpg'));
    rendered++;
    console.log('watch ok');
  }

  if (want('header')) {
    await renderHtml(page, headerHtml(), 3840, 1646, path.join(OUT, 'header/header-3840x1646.jpg'));
    rendered++;
    console.log('header ok');
  }

  if (want('iae')) {
    await renderHtml(page, iaeCardHtml(), 1920, 1080, path.join(OUT, 'iae/event-card-1920x1080.jpg'));
    await renderHtml(page, iaeDetailHtml(), 1080, 1920, path.join(OUT, 'iae/event-detail-1080x1920.jpg'));
    rendered += 2;
    console.log('iae ok');
  }

  if (want('cpp')) {
    // Text per locale is in STORE/custom-pages.json. [[...]] marks the lime words.
    const text = JSON.parse(fs.readFileSync(path.join(REPO, 'STORE/custom-pages.json'), 'utf8'));
    const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
    // Words the browser would split across lines in Thai and Chinese.
    const whole = s => s.replace(/แลนด์มาร์ก|ความสำเร็จ|对照|對照|附上|注明/g, '<span style="white-space:nowrap">$&</span>');
    const lime = s => whole(esc(s).replace(/\[\[(.+?)\]\]/g, '<span class="lime">$1</span>'));
    const cpps = {
      run: ['1-run-tracking', [
        ['runner-dawn.jpg', '50% 40%', 'en-default-42-so-close-1.png'],
        ['long-bridge.jpg', '36% 50%', 'en-default-43-hit-3.png'],
        ['mountain-trail.jpg', '50% 50%', 'en-default-45-finish.png'],
      ]],
      steps: ['2-step-counting', [
        ['daily-number-stairs.jpg', '50% 30%', 'en-default-11-day-yourNumber.png'],
        ['alt-sun-runner.jpg', '50% 90%', 'en-default-22-week-forComparison.png'],
        ['stone-arch.jpg', '40% 60%', 'en-default-08-today.png'],
      ]],
      stairs: ['3-stairs-landmarks', [
        ['stone-arch.jpg', '40% 60%', 'en-default-24-week-climb.png'],
        ['track-from-above.jpg', '50% 40%', 'en-default-53-collection-detail.png'],
        ['observation-tower.jpg', '50% 40%', 'en-default-51-collection.png'],
      ]],
    };
    for (const loc of locales) {
      // en-US stays at cpp/<page>, where the upload workflow looks for it.
      const root = loc === 'en-US' ? path.join(OUT, 'cpp') : path.join(OUT, 'cpp-localized', loc);
      for (const [key, [dir, items]] of Object.entries(cpps)) {
        for (let i = 0; i < items.length; i++) {
          const [bg, pos, shot] = items[i];
          await renderHtml(page, framedShotHtml(loc, bg, pos, lime(text[loc].headlines[key][i]), shot), W, H, path.join(root, dir, `0${i + 1}.jpg`), () => window.fit());
          rendered++;
        }
      }
      console.log(`cpp ${loc} ok`);
    }
  }

  if (want('screenshots')) {
    const enExtras = {
      'en-US': [
        ['mountain-trail.jpg', '50% 50%', 'Five landmarks in <span class="lime">one route map</span>', 'en-default-45-finish.png'],
        ['alt-sun-runner.jpg', '50% 40%', 'Your weekly recap, <span class="lime">in real scale</span>', 'en-default-22-week-forComparison.png'],
        ['track-from-above.jpg', '50% 50%', 'Every feat cited. <span class="lime">Zero tracking.</span>', 'en-default-53-collection-detail.png'],
      ],
      'en-GB': [
        ['mountain-trail.jpg', '50% 50%', 'One run, <span class="lime">five landmark feats</span>', 'en-default-45-finish.png'],
        ['alt-sun-runner.jpg', '50% 40%', 'Your week of steps, <span class="lime">to scale</span>', 'en-default-22-week-forComparison.png'],
        ['track-from-above.jpg', '50% 50%', 'Sources cited. <span class="lime">No ads or tracking.</span>', 'en-default-53-collection-detail.png'],
      ],
      'en-CA': [
        ['mountain-trail.jpg', '50% 50%', 'GPS trail map <span class="lime">with every feat</span>', 'en-default-45-finish.png'],
        ['alt-sun-runner.jpg', '50% 40%', 'See your whole week <span class="lime">at a glance</span>', 'en-default-22-week-forComparison.png'],
        ['track-from-above.jpg', '50% 50%', 'Verified facts. <span class="lime">Private on device.</span>', 'en-default-53-collection-detail.png'],
      ],
      'en-AU': [
        ['mountain-trail.jpg', '50% 50%', 'Track every run <span class="lime">on a live map</span>', 'en-default-45-finish.png'],
        ['alt-sun-runner.jpg', '50% 40%', 'Your weekly kilometres, <span class="lime">visualised</span>', 'en-default-22-week-forComparison.png'],
        ['track-from-above.jpg', '50% 50%', 'Real sources. <span class="lime">No account needed.</span>', 'en-default-53-collection-detail.png'],
      ],
    };

    for (const loc of locales) {
      const hs = readHeadlines(loc);
      const primaryShots = [
        ['stone-arch.jpg', '50% 58%', highlightLastPhrase(hs[0], loc), 'en-default-08-today.png'],
        ['runner-dawn.jpg', '50% 35%', highlightLastPhrase(hs[1], loc), 'en-default-42-so-close-1.png'],
        ['track-from-above.jpg', '50% 50%', highlightLastPhrase(hs[2], loc), 'en-default-51-collection.png'],
      ];
      for (let i = 0; i < 3; i++) {
        const [bg, pos, hl, shot] = primaryShots[i];
        await renderHtml(page, framedShotHtml(loc, bg, pos, hl, shot), W, H, path.join(OUT, 'screenshots', loc, `0${i + 1}.jpg`), () => window.fit());
        rendered++;
      }
      if (enExtras[loc]) {
        for (let i = 0; i < enExtras[loc].length; i++) {
          const [bg, pos, hl, shot] = enExtras[loc][i];
          await renderHtml(page, framedShotHtml(loc, bg, pos, hl, shot), W, H, path.join(OUT, 'screenshots', loc, `0${i + 4}.jpg`), () => window.fit());
          rendered++;
        }
      } else {
        // Non-English slots 4-6: pure full-bleed real UI screens (no mismatched English caption banner)
        const extras = ['en-default-45-finish.png', 'en-default-22-week-forComparison.png', 'en-default-53-collection-detail.png'];
        for (let i = 0; i < extras.length; i++) {
          await renderHtml(
            page,
            `<!doctype html><html><meta charset="utf-8"><body style="margin:0;width:${W}px;height:${H}px;background:#000"><img src="${shotUrl(extras[i])}" style="width:${W}px;height:${H}px;display:block"></body></html>`,
            W, H,
            path.join(OUT, 'screenshots', loc, `0${i + 4}.jpg`)
          );
          rendered++;
        }
      }
      console.log(`screenshots/${loc} ok`);
    }
  }

  if (want('search') && !skipSearch) {
    const cfgA = { file: 'search-subway-steps.jpg', pos: 0.5, dx: 0, z: 1 };
    const cfgB = { file: 'search-silhouette-stairs.jpg', pos: 0.32, dx: 600, z: 1.34 };
    for (const loc of locales) {
      const hs = readHeadlines(loc);
      await renderHtml(page, searchFilmHtml(cfgA, hs[0], loc), 3840, 2560, path.join(OUT, 'search', `search-${loc}.jpg`), () => window.go());
      rendered++;
      console.log(`search/${loc} ok`);
    }
    if (locales.includes('en-US')) {
      const hs = readHeadlines('en-US');
      await renderHtml(page, searchFilmHtml(cfgB, hs[0], 'en-US'), 3840, 2560, path.join(OUT, 'search', 'alternate-red-stairs-en-US.jpg'), () => window.go());
      rendered++;
    }
  }

  const tmp = path.join(OUT, '.tmp.html');
  if (fs.existsSync(tmp)) fs.unlinkSync(tmp);
  await br.close();
  console.log(`DONE: ${rendered} assets rendered in ${OUT}`);
})();
