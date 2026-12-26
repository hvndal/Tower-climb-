// Renders the App Store art. usage: node scripts/store_art.js brief <outdir>
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
const B=path.resolve(process.argv[2]),OUT=path.resolve(process.argv[3]);
const ph=n=>`file://${B}/photos/${n}.jpg`;
const mark=`file://${B}/logo/logo/mark-on-dark.svg`;
const L='#C6FF3D',INK='#050E14';
const css=`@font-face{font-family:Ar;src:url(file://${B}/fonts/Archivo-Variable.ttf);font-weight:100 900;font-stretch:62% 125%}
*{box-sizing:border-box;margin:0}body{font-family:Ar;color:#fff;background:${INK};overflow:hidden;position:relative;-webkit-font-smoothing:antialiased}
body>*,.a{position:absolute}
.bg{inset:0;background-size:cover}
.hl{font-weight:900;font-stretch:115%;letter-spacing:-.025em;line-height:1.0;text-wrap:balance}
.l{color:${L}}
.phone{width:413px;height:872px;border-radius:66px;background:#050507;padding:10px;transform-origin:0 0;box-shadow:0 30px 80px rgba(0,0,0,.6),0 0 0 2px rgba(255,255,255,.16)}
.s{position:relative;width:393px;height:852px;border-radius:56px;overflow:hidden;background:${INK}}
.s *{position:absolute}.s .bar *{position:static}.s span.l{position:static}
.isl{left:134px;top:11px;width:125px;height:36px;border-radius:20px;background:#000;z-index:9}
.big{left:28px;right:20px;bottom:158px;font-weight:880;font-size:45px;line-height:.98;font-stretch:112%;letter-spacing:-.03em}
.sm{left:28px;right:20px;bottom:120px;font-weight:600;font-size:18px;color:rgba(255,255,255,.82)}
.bar{left:20px;right:20px;bottom:28px;height:64px;border-radius:32px;display:flex;align-items:center;justify-content:space-between;padding:0 6px 0 24px;font-weight:650;font-size:16px;background:linear-gradient(180deg,rgba(255,255,255,.24),rgba(255,255,255,.1));box-shadow:inset 0 1px 0 rgba(255,255,255,.45);backdrop-filter:blur(16px)}
.bar b{display:flex;height:52px;min-width:88px;padding:0 18px;border-radius:26px;align-items:center;justify-content:center;font-weight:850;font-size:19px;background:${L};color:${INK}}
.shade{inset:0;background:linear-gradient(180deg,rgba(5,14,20,.1) 30%,rgba(5,14,20,.55) 55%,${INK} 82%)}
.tile{width:168px;height:220px;border-radius:24px;overflow:hidden;background-size:cover;background-position:center}
.tile i{left:0;right:0;bottom:0;padding:40px 14px 14px;background:linear-gradient(transparent,rgba(5,14,20,.92));font-style:normal;font-weight:850;font-size:18px;line-height:1.05}`;
const img=(n,pos='50% 50%',f='')=>`<div class=bg style="background-image:url(${ph(n)});background-position:${pos};filter:${f}"></div>`;
const tab=(a='Go')=>`<div class=bar><span>Today</span><span>Collection</span><b>${a}</b></div>`;
const run=(d)=>`<div class=bar><span>${d}</span><span>6:00 /km</span><b style="background:#fff">Pause</b></div>`;
const tile=(x,y,p,t,pos='50% 50%')=>`<div class=tile style="left:${x}px;top:${y}px;background-image:url(${ph(p)});background-position:${pos}"><i>${t}</i></div>`;
const S={
 reveal:img('feat-colosseum','38% 50%','saturate(.8) contrast(1.1)')+`<div class=shade></div><div class=big>You did a<br><span class=l>Colosseum.</span></div><div class=sm>16 flights, 48 metres</div>`+tab(),
 count:img('onboarding-teal-runner','50% 30%')+`<div class=shade></div><div style="left:24px;bottom:300px;font-weight:900;font-size:150px;letter-spacing:-.05em;line-height:.8">240<span class=l style="font-size:54px;color:#fff"> m</span></div><div class=big style="bottom:152px;font-size:34px">to the <span class=l>Golden Gate Bridge</span></div><div style="left:28px;right:28px;bottom:124px;height:6px;border-radius:3px;background:#ffffff33"><div style="left:0;top:0;bottom:0;width:91%;border-radius:3px;background:${L}"></div></div>`+run('2.5 km'),
 hit:img('feat-golden-gate','36% 50%')+`<div class=shade></div><div class=big style="bottom:172px">You just ran the <span class=l>Golden Gate Bridge.</span></div><div class=sm>Next: York’s city walls, 660 m</div>`+run('2.7 km'),
 map:`<div class=bg style="background:linear-gradient(#0d252c,${INK} 75%);"></div><div class=bg style="background-image:linear-gradient(#ffffff12 6px,transparent 6px),linear-gradient(90deg,#ffffff12 6px,transparent 6px);background-size:66px 66px"></div><svg style="left:0;top:0" width=393 height=852><path d="M108 610C70 520 90 430 180 380S200 250 260 225S390 220 385 300S300 400 320 470S400 560 390 610" transform="translate(-20 -20)" fill=none stroke="#fff" stroke-width=9 stroke-linecap=round /><g fill="#fff" stroke="${INK}" stroke-width=4><circle cx=110 cy=398 r=9 /><circle cx=206 cy=268 r=9 /><circle cx=300 cy=194 r=9 /><circle cx=364 cy=287 r=9 /><circle cx=370 cy=590 r=11 fill="${L}"/></g></svg><div style="left:128px;top:390px;font-weight:700">Apollo 11 moonwalk</div><div style="left:40px;top:260px;font-weight:700">Champs-Élysées</div><div style="left:255px;top:162px;font-weight:700">Golden Gate</div><div class=big style="bottom:172px">One run.<br>Five feats.</div><div class=sm>5.3 km, 31:48</div>`+tab('Share'),
 collection:`<div style="left:24px;top:70px;font-weight:900;font-size:36px;font-stretch:115%">Collection</div>`+tile(20,128,'feat-colosseum','A Colosseum of flights')+tile(204,128,'feat-golden-gate','Golden Gate Bridge','30% 50%')+tile(20,364,'tokyo-tower','Tokyo Tower')+tile(204,364,'han-river-bridge','Across the Han')+tile(20,600,'deep-diver','A deep dive')+tile(204,600,'snail','Faster than a snail')+tab(),
 week:img('alt-orange-runner','50% 30%')+`<div class=shade></div><div style="left:28px;top:84px;font-weight:700;font-size:19px">Your week</div><div class=big style="bottom:222px;font-size:56px">31 km<br><span class=l>on foot.</span></div><div class=sm style="bottom:180px;font-size:21px">Most of a marathon.</div>`+tab('Share'),
 stairs:img('daily-number-stairs','50% 40%','brightness(.9)')+`<div class=shade></div><div style="left:24px;bottom:260px;font-weight:900;font-size:170px;letter-spacing:-.05em;line-height:.8">16</div><div class=sm style="bottom:214px;font-size:24px">flights today</div><div class=sm style="bottom:150px;font-size:18px">48 metres straight up</div>`+tab(),
 today:img('daily-number-stairs','50% 40%','brightness(.9)')+`<div class=shade></div><div style="left:24px;bottom:260px;font-weight:900;font-size:128px;letter-spacing:-.05em;line-height:.8">8,412</div><div class=sm style="bottom:222px;font-size:24px">steps today</div><div class=sm style="bottom:150px;font-size:18px">6.1 km on foot · 16 flights</div>`+tab(),
};
const phone=(k,x,y,sc,rot=0)=>`<div class=phone style="left:${x}px;top:${y}px;transform:rotate(${rot}deg) scale(${sc})"><div class=s>${S[k]}<div class=isl></div></div></div>`;
const head=(t,x,y,w,size=128,align='left')=>`<div class=hl style="left:${x}px;top:${y}px;width:${w}px;font-size:${size}px;text-align:${align}">${t}</div>`;
const W=1320,H=2868,pieces=[];
const add=(name,w,h,body,slices=1)=>pieces.push({name,w,h,body,slices});
const veil=`<div class=bg style="background:linear-gradient(180deg,${INK} 3%,rgba(5,14,20,.72) 24%,rgba(5,14,20,.15) 55%,${INK} 97%)"></div>`;
const shot=(bg,pos,title,screen)=>img(bg,pos)+`<div class=bg style="background:linear-gradient(180deg,${INK} 8%,rgba(5,14,20,.6) 45%,${INK})"></div>`+head(title,90,170,1140)+phone(screen,(W-413*2.35)/2,700,2.35);
// main set: two split pairs, then three singles
add('screenshots/01-02',W*2,H,img('feat-colosseum','50% 62%')+veil+head('Your step count, as a <span class=l>real feat</span>',90,170,1100)+head('Every <span class=l>stair climb</span> adds to your Collection',W+130,170,1100)+phone('reveal',W-470,760,2.3,-6)+phone('collection',2120,1650,1.45,5),2);
add('screenshots/03-04',W*2,H,img('feat-golden-gate','50% 55%')+veil+`<svg style="left:0;top:0" width=${W*2} height=${H}><path d="M-20 2500C500 2200 800 2780 1320 2520S2100 2200 2660 2420" fill=none stroke="${L}" stroke-width=22 stroke-linecap=round /></svg>`+head('<span class=l>GPS run tracker</span> that counts down',90,170,1100)+head('to <span class=l>landmarks</span> as you move',W+110,170,1100)+phone('count',150,720,2.2,-3)+phone('hit',W+250,780,2.2,3),2);
add('screenshots/05',W,H,shot('daily-number-stairs','50% 30%','Today’s <span class=l>steps</span>, straight from Apple Health','today'));
add('screenshots/06',W,H,shot('alt-orange-runner','50% 50%','Your week, <span class=l>in one look</span>','week'));
add('screenshots/07',W,H,shot('alt-sun-runner','50% 100%','No account. No ads. <span class=l>No tracking.</span>','map'));
// product page header: art safe area 1646x661 at (1097,493)
add('header/header-3840x1646',3840,1646,img('feat-golden-gate','50% 58%','saturate(.9)')+`<div class=bg style="background:radial-gradient(ellipse 1500px 800px at 50% 50%,rgba(5,14,20,.9),rgba(5,14,20,.35))"></div>`+phone('reveal',260,330,1.45,-9)+phone('collection',640,620,1.05,-4)+phone('count',2990,300,1.45,9)+phone('week',2760,660,1.05,4)+`<img src="${mark}" style="left:1845px;top:505px;height:150px;width:150px;object-fit:contain">`+head('You did something great today.',1097,690,1646,104,'center')+head('<span class=l>Factum tells you what.</span>',1097,930,1646,128,'center'));
// search results: art safe area 2168x1030 at (836,765)
add('search/search-3840x2560',3840,2560,img('feat-colosseum','50% 60%')+`<div class=bg style="background:linear-gradient(90deg,rgba(5,14,20,.95) 30%,rgba(5,14,20,.45))"></div>`+head('Your steps,<br>as <span class=l>real feats</span>',850,880,1400,176)+`<div class=hl style="left:856px;top:1330px;width:1000px;font-size:64px;font-weight:650;line-height:1.25">Walk, run and stair climbs, matched to places you know.</div>`+phone('reveal',2230,620,1.45,-4)+phone('count',2900,900,1.45,6));
// custom product pages
const cpp=(dir,list)=>list.forEach(([bg,pos,t,sc],i)=>add(`custom-pages/${dir}/0${i+1}`,W,H,shot(bg,pos,t,sc)));
cpp('1-run-tracking',[['onboarding-teal-runner','50% 40%','Count down to the <span class=l>next feat</span>','count'],['feat-golden-gate','36% 50%','Reach it <span class=l>mid-run</span>','hit'],['alt-tunnel-runner','50% 50%','See your <span class=l>route map</span> after','map']]);
cpp('2-step-counting',[['daily-number-stairs','50% 30%','Your <span class=l>steps and distance</span> today','today'],['alt-sun-runner','50% 100%','A <span class=l>weekly recap</span> of every step','week'],['feat-colosseum','40% 60%','Numbers that <span class=l>mean something</span>','reveal']]);
cpp('3-stairs-landmarks',[['feat-colosseum','40% 60%','16 flights? You did a <span class=l>Colosseum.</span>','reveal'],['tokyo-tower','50% 40%','Climb toward <span class=l>real landmarks</span>','stairs'],['space-earth','50% 20%','Keep every <span class=l>height you match</span>','collection']]);
(async()=>{const br=await chromium.launch(),p=await br.newPage();const tmp=path.join(OUT,'.page.html');fs.mkdirSync(OUT,{recursive:true});
 for(const x of pieces){await p.setViewportSize({width:x.w,height:x.h});
  fs.writeFileSync(tmp,`<!doctype html><meta charset=utf-8><style>${css}body{width:${x.w}px;height:${x.h}px}</style><body>${x.body}`);
  await p.goto('file://'+tmp);await p.evaluate(async()=>{await document.fonts.ready;await Promise.all([...document.images].map(i=>i.decode().catch(()=>{})))});await p.waitForTimeout(500);
  if(x.slices===1){const f=path.join(OUT,x.name+'.png');fs.mkdirSync(path.dirname(f),{recursive:true});await p.screenshot({path:f});}
  else{const [a,b]=x.name.split('/')[1].split('-');for(const [i,n] of [a,b].entries()){const f=path.join(OUT,'screenshots',n+'.png');fs.mkdirSync(path.dirname(f),{recursive:true});await p.screenshot({path:f,clip:{x:i*x.w/2,y:0,width:x.w/2,height:x.h}});}}
 }
 fs.unlinkSync(tmp);await br.close();console.log(pieces.length,'pieces')})();
