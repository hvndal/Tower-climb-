// Cinematic 35mm search result art. usage: node scripts/store_search_film.js <repo> <outdir> [locales...]
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
const R=path.resolve(process.argv[2]),OUT=path.resolve(process.argv[3]),only=process.argv.slice(4);
const b64=f=>'data:image/jpeg;base64,'+fs.readFileSync(f).toString('base64');
const shots={ A:{src:`${R}/brief/photos/search-subway-steps.jpg`,pos:.5,dx:0,z:1}, B:{src:`${R}/brief/photos/search-silhouette-stairs.jpg`,pos:.32,dx:600,z:1.34} };
const head=l=>{const m=fs.readFileSync(`${R}/STORE/${l}.md`,'utf8').split('## Screenshot headlines')[1].match(/^1\.\s*(.+)$/m);return m[1].trim()};
const locales=fs.readdirSync(`${R}/STORE`).filter(f=>f.endsWith('.md')&&f!=='events-and-pages.md').map(f=>f.slice(0,-3));
const page=(shot,text,lang)=>{const rtl=/^(ar|he|ur)/.test(lang);return `<!doctype html><html lang="${lang}"><meta charset=utf-8><style>
@font-face{font-family:Ar;src:url(data:font/ttf;base64,${fs.readFileSync(`${R}/brief/fonts/Archivo-Variable.ttf`).toString('base64')});font-weight:100 900;font-stretch:62% 125%}
body{margin:0;width:3840px;height:2560px;overflow:hidden;background:#000}canvas{display:block}
#t{position:absolute;left:880px;bottom:830px;width:1300px;font-family:Ar,sans-serif;font-weight:850;font-stretch:112%;font-size:190px;line-height:1.08;letter-spacing:${/^(ar|he|ur|hi|bn|pa|gu|or|ta|te|kn|ml|mr|th)/.test(lang)?'0':'-.022em'};color:#fff4e2;text-wrap:balance;text-shadow:0 0 40px rgba(255,190,110,.28),0 4px 30px rgba(0,0,0,.85);direction:${rtl?'rtl':'ltr'}}
#r{position:absolute;left:886px;bottom:765px;width:200px;height:12px;background:#C6FF3D}</style>
<canvas id=c width=3840 height=2560></canvas><img id=logo src="data:image/png;base64,${fs.readFileSync(`${R}/brief/logo/logo/logo-on-dark.png`).toString('base64')}" style="position:absolute;left:868px;top:785px;height:185px;filter:drop-shadow(0 4px 26px rgba(0,0,0,.8))"><div id=t></div><div id=r></div><script>
window.go=async()=>{const W=3840,H=2560,c=document.getElementById('c').getContext('2d');
const im=new Image();im.src=${JSON.stringify('SRC')};await im.decode();
const s=Math.max(W/im.width,H/im.height)*${shot.z},w=im.width*s,h=im.height*s,x=(W-w)/2+${shot.dx},y=(H-h)*${shot.pos};
const draw=(dx=0,dy=0,z=1)=>c.drawImage(im,x+dx-(w*(z-1))/2,y+dy-(h*(z-1))/2,w*z,h*z);
c.filter='contrast(1.12) brightness(.92) saturate(.9) blur(1.5px)';draw();
// slow shutter: trails that climb, plus a gentle zoom smear toward the edges
for(let i=1;i<=9;i++){c.globalAlpha=.16*(1-i/11);draw(i*7,i*16)}
for(let i=1;i<=6;i++){c.globalAlpha=.07;draw(0,0,1+i*.006)}
c.globalAlpha=.55;c.filter='contrast(1.12) brightness(.92) saturate(.9)';draw();
// the drag of a slow shutter: dark shapes smear sideways into the light
c.globalCompositeOperation='darken';for(let i=1;i<=12;i++){c.globalAlpha=.17*(1-i/14);draw(-i*14,i*4)}c.globalCompositeOperation='source-over';
// halation: warm bloom around the highlights
c.globalAlpha=.55;c.globalCompositeOperation='screen';c.filter='brightness(.62) contrast(2.4) blur(48px) sepia(1) saturate(3) hue-rotate(-14deg)';draw();
c.filter='none';c.globalAlpha=1;
// grade: teal shadows, amber highlights
c.globalCompositeOperation='screen';c.fillStyle='rgb(4,26,34)';c.fillRect(0,0,W,H);
c.globalCompositeOperation='multiply';let g=c.createLinearGradient(0,0,W,H);g.addColorStop(0,'#cfe6ea');g.addColorStop(.55,'#ffe4bc');g.addColorStop(1,'#e8c9a4');c.fillStyle=g;c.fillRect(0,0,W,H);
c.globalCompositeOperation='source-over';g=c.createLinearGradient(0,H*.3,W*.62,H*.75);g.addColorStop(0,'rgba(2,10,14,0)');c.fillStyle=g;
g=c.createRadialGradient(1500,1500,150,1500,1500,1500);g.addColorStop(0,'rgba(2,9,13,.72)');g.addColorStop(1,'rgba(2,9,13,0)');c.fillStyle=g;c.fillRect(0,0,W,H);
g=c.createRadialGradient(W/2,H/2,H*.45,W/2,H/2,W*.62);g.addColorStop(0,'rgba(0,0,0,0)');g.addColorStop(1,'rgba(0,0,0,.66)');c.fillStyle=g;c.fillRect(0,0,W,H);
// a light leak on the right edge
c.globalCompositeOperation='screen';g=c.createRadialGradient(W*1.02,H*.28,0,W*1.02,H*.28,1100);g.addColorStop(0,'rgba(255,110,40,.42)');g.addColorStop(1,'rgba(255,110,40,0)');c.fillStyle=g;c.fillRect(0,0,W,H);
// 35mm grain, seeded so every render matches
let seed=35;const rnd=()=>(seed=(seed*16807)%2147483647)/2147483647;
const n=document.createElement('canvas');n.width=W/2.4|0;n.height=H/2.4|0;const nc=n.getContext('2d'),d=nc.createImageData(n.width,n.height);
for(let i=0;i<d.data.length;i+=4){const v=128+(rnd()+rnd()+rnd()-1.5)*92;d.data[i]=d.data[i+1]=d.data[i+2]=v;d.data[i+3]=255}nc.putImageData(d,0,0);
c.globalCompositeOperation='overlay';c.globalAlpha=.62;c.drawImage(n,0,0,W,H);c.globalAlpha=1;c.globalCompositeOperation='source-over';
const t=document.getElementById('t');t.textContent=${JSON.stringify(text)};await document.fonts.ready;
let f=190;while(f>90&&(t.offsetHeight>660||t.scrollWidth>t.clientWidth)){f-=6;t.style.fontSize=f+'px'}};
</script>`};
(async()=>{fs.mkdirSync(OUT,{recursive:true});const br=await chromium.launch(),p=await br.newPage({viewport:{width:3840,height:2560}});const tmp=path.join(OUT,'.p.html');
 const jobs=[];for(const l of (only.length?only:locales))jobs.push(['A',l]);jobs.push(['B','en-US']);
 for(const [k,l] of jobs){const shot=shots[k];fs.writeFileSync(tmp,page(shot,head(l),l).replace('"SRC"',JSON.stringify(b64(shot.src))));
  await p.goto('file://'+tmp);await p.evaluate(()=>go());
  await p.screenshot({path:path.join(OUT,k==='A'?`search-${l}.jpg`:`alternate-red-stairs-${l}.jpg`),type:'jpeg',quality:90});}
 fs.unlinkSync(tmp);await br.close();console.log(jobs.length,'rendered')})();
