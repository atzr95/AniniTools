/* ?still stops all live values, for pictures. ?notorch, ?low and ?fail show a phone without a torch, an empty battery and a report choice that cannot be saved. */
const Q=new URLSearchParams(location.search), still=Q.has('still'), torch=!Q.has('notorch');
const calm=matchMedia('(prefers-reduced-motion: reduce)').matches;
const $=(s,r=document)=>r.querySelector(s), $$=(s,r=document)=>[...r.querySelectorAll(s)];
const IC={light:0xe295,off:0xe294,red:0xe42f,screen:0xe5c6,back:0xe092,info:0xe33d,next:0xe15f,more:0xe246,micoff:0xe3e5,gpsoff:0xe3aa,tune:0xe683,star:0xe5f9,star0:0xe5fa,add:0xe047,low:0xe0d0,
  strobe:0xe0ee,sos:0xf07c7,level:0xea01,compass:0xe248,concert:0xe415,magnetic:0xea02,mic:0xe3e1,altitude:0xe648,vibration:0xe6a0,acceleration:0xe5e0,
  battery:0xe0d2,gps:0xe2dc,rotation:0xe55f,gyro:0xe540,near:0xf04c5,pressure:0xe184,
  location:0xe3ab,tuner:0xea03,check:0xe256,ok:0xe156,error:0xe238};
const ic=(n,c='',st='')=>`<i class="${c}" style="${st}" aria-hidden="true">&#${IC[n]};</i>`;
/* The full name of each tool. The key is also its icon, its route and its colour class. */
const NAME={level:'Spirit level',compass:'Compass',concert:'Concert mode',magnetic:'Magnetic field',mic:'Microphone level',altitude:'Altitude calculator',vibration:'Vibration analyzer',acceleration:'Acceleration meter',location:'My location',tuner:'Tuner',check:'Sensor check'};
const name=(k,c='s')=>`<span class="name">${ic(k,c)}<span>${NAME[k]}</span></span>`;
const toolOf=r=>r=='stage'?'concert':r.replace(/-(ok|gate|off|quiet|low|missing)$/,'');
const esc=s=>s.replace(/[&<>"]/g,c=>`&#${c.charCodeAt()};`);
const wide=()=>innerWidth>=700;

/* ---------- state ---------- */
const S={on:false,mode:torch?'normal':'red',hz:5,sos:'SOS',bright:100,color:'#ffffff',hue:210,custom:false,auto:10,left:582,panel:false,lightFrom:'home',
  mic:true,gps:true,pitch:5,roll:1,zp:0,zr:0,magZero:0,since:{},sens:50,alert:true,share:false,saving:false,failed:false,open:null,view:{},sea:1013.3,
  low:Q.has('low'),cents:2,quiet:false,near:'',tested:0,lacks:[], // battery nearly empty; the tone it hears; the proximity reading, '' until one came; seconds on Sensor check; sensors this phone does not have
  lang:'en',text:'I ❤️ MUSIC',style:'LED',ink:'#ff7bc4',inkHue:210,inkCustom:false,speed:40,size:80,effect:'None',beat:false,fav:['I ❤️ MUSIC'],done:false};
let T=0;

/* One function gives the value now and at any past second, so a chart always ends on the number shown.
   [value at start, size of the wave, seed, long-run middle if it differs from the start value] */
const SIG={mag:[12.6,1.6,1],mic:[-29.4,9,3,-31],alt:[66,.4,4],baro:[71.4,.15,5],vib:[1.84,.4,6,1.37],op:[5,.12,13],or:[1,.1,14],kmh:[42.6,2.2,7],
  acc:[.12,.09,8],gyro:[.021,.012,9],hpa:[1004.8,.05,10],g:[9.79,.03,16],fix:[6,.4,15],head:[273,.8,12],tp:[0,.12,13],tr:[0,.1,14]};
const wave=(t,s)=>(Math.sin(t*.9+s*2)+Math.sin(t*.37+s*5)+.6*Math.sin(t*2.3+s))/2.6;
const PEAK={mag:[-36,31.8,3],vib:[-22,3.07,2],mic:[-14,-25,2]};
const BASE=47.2; // µT; total field = baseline + change
/* Distance from A4 in cents: it starts low, then the string is tightened. null = no tone. */
const cents=t=>S.quiet&&t>-3?null:S.cents+1.2*(wave(t,11)-wave(0,11))-20/(1+Math.exp((t+6)*1.8));
function at(k,t){
  if(k=='field')return BASE+raw('mag',t);
  if(k=='hz'){const c=cents(t);return c==null?null:440*2**(c/1200)}
  const v=raw(k,t); return k=='mag'?Math.abs(v-S.magZero):k=='vib'||k=='gyro'||k=='acc'?Math.abs(v):v;
}
function raw(k,t){
  const [b,a,s,mid]=SIG[k], w0=wave(0,s); let v=b+a*(wave(t,s)-w0);
  if(mid!=null)v=mid+a*wave(t,s)+(b-mid-a*w0)*Math.exp(-((t/8)**2));
  if(PEAK[k]){const [p,h,w]=PEAK[k],m=Math.exp(-(((t-p)/w)**2)); v=v*(1-m)+h*m;}
  return v;
}
const now=k=>at(k,T);
const since=k=>S.since[k]??-60;
const hist=(k,n=90)=>Array.from({length:n},(_,i)=>{const t=T-60+60*i/(n-1);return t<since(k)?null:at(k,t)});
const seen=k=>hist(k).filter(v=>v!=null);
const stat=(k,def,f)=>k in S.since?f(seen(k)):def;
const max=a=>a.length?Math.max(...a):0, avg=a=>a.length?a.reduce((x,y)=>x+y,0)/a.length:0;
const n1=v=>(v<-.04?'−':'')+Math.abs(v).toFixed(1);
const tilt=()=>[S.pitch-S.zp+now('tp'),S.roll-S.zr+now('tr')];
const lean=()=>Math.hypot(...tilt()); // pitch and roll as one angle
const isLevel=()=>lean()<.5;
const strength=()=>Math.min(100,Math.round(now('mag')*S.sens/25));
const signal=p=>p<10?'No signal':p<35?'Weak':p<60?'Moderate':p<85?'Strong':'Very strong';
const shake=v=>v<.5?'Still':v<1.5?'Light':v<4?'Moderate':'Strong';
const tuned=()=>{const c=cents(T);return c==null?'none':Math.abs(c)<=5?'ok':c<0?'low':'high'};
const LAT=3.13904, LON=101.68692, lon=()=>LON-Math.floor(T)*.0001; // it moves west, one fix each second
const fixWord=m=>m<=10?'Accurate':m<=30?'Fair':'Rough';
const DIR=['North','North-east','East','South-east','South','South-west','West','North-west'];
const clock=s=>`${s/60|0}:${String(s%60).padStart(2,0)}`;

/* Live text: any element with data-v="name" */
const V={
  mag:()=>n1(now('mag')), str:()=>signal(strength()), pct:()=>strength()+' %', magmax:()=>n1(stat('mag',31.8,max))+' µT', field:()=>n1(now('field'))+' µT',
  base:()=>n1(BASE+S.magZero)+' µT',
  mic:()=>n1(now('mic')), micavg:()=>n1(stat('mic',-27.5,avg))+' dBFS', micpk:()=>n1(stat('mic',-25,a=>a.length?Math.max(...a):now('mic')))+' dBFS',
  hz:()=>now('hz')==null?'–':n1(now('hz'))+' Hz', cents:()=>{const c=Math.round(cents(T));return(c>0?'+':c<0?'−':'')+Math.abs(c)+' cents'}, tone:()=>now('hz')==null?'No tone':'Tone heard',
  lat:()=>LAT.toFixed(4)+'° N', lon:()=>lon().toFixed(4)+'° E', lat5:()=>LAT.toFixed(5)+'°', lon5:()=>lon().toFixed(5)+'°', fix:()=>Math.round(now('fix'))+' m', fixword:()=>fixWord(now('fix')),
  usual:()=>now('field')<25?'Weaker than usual':now('field')>65?'Stronger than usual':'Normal', lying:()=>isLevel()?'Level':'Tilted', turn:()=>now('gyro')<.1?'Not turning':'Turning', still:()=>Math.abs(now('g')-9.8)<.3?'Still':'Moving', grav:()=>now('g').toFixed(2)+' m/s²', altm:()=>n1(now('alt'))+' m',
  alt:()=>n1(now('alt')), ft:()=>(now('alt')*3.28084).toFixed(1)+' ft', baro:()=>n1(now('baro'))+' m', diff:()=>n1(now('baro')-now('alt'))+' m',
  hpa:()=>n1(now('hpa'))+' hPa', vib:()=>now('vib').toFixed(2), shake:()=>shake(now('vib')), vibavg:()=>stat('vib',1.52,avg).toFixed(2)+' m/s²', vibpk:()=>stat('vib',3.07,max).toFixed(2)+' m/s²',
  kmh:()=>n1(now('kmh')), ms:()=>n1(now('kmh')/3.6)+' m/s', gyro:()=>now('gyro').toFixed(3)+' rad/s',
  head:()=>String(Math.round(now('head'))), dir:()=>DIR[Math.round(now('head')/45)%8], pitch:()=>n1(tilt()[0])+'°', roll:()=>n1(tilt()[1])+'°', ori:()=>V.pitch()+', '+V.roll(),
  top:()=>n1(max(seen('kmh')))+' km/h', pacc:()=>max(seen('acc')).toFixed(2)+' m/s²', pbrk:()=>('acc' in S.since?'0.00':'0.28')+' m/s²',
  left:()=>clock(S.left)+' left', lev:()=>n1(lean()), note:()=>now('hz')==null?'No clear pitch':`Pitch A4, ${Math.round(now('hz'))} Hz`,
  accel:()=>now('acc').toFixed(2), move:()=>raw('acc',T)>.5?'Accelerating':raw('acc',T)<-.5?'Braking':'Steady'
};
const v=k=>`<span data-v="${k}">${V[k]()}</span>`;

/* ---------- graphics: any element with data-g="name" ---------- */
const svg=(w,h,b)=>`<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" aria-hidden="true">${b}</svg>`;
const C=Object.fromEntries(['background','surface','raised','line','control','text','good'].map(k=>[k,`var(--color-${k})`])); C.muted='var(--color-text-muted)';C.zone='var(--color-good-zone)';
for(const k of ['ink','tick','ghost','well'])C[k]=`var(--${k})`; // set by the tile or instrument it is drawn in
const area='color-mix(in srgb,var(--ink) 22%,transparent)'; // under a line
const txt=(x,y,s,o='')=>`<text x="${x}" y="${y}" fill="${C.muted}" font-size="13" ${o}>${s}</text>`;
const halo=`stroke="var(--ground,${C.background})" stroke-width="8" stroke-linejoin="round" paint-order="stroke"`;
function pathOf(a,x0,w,y){let d='',pen=0;a.forEach((q,i)=>{if(q==null){pen=0;return}d+=(pen?'L':'M')+(x0+w*i/(a.length-1)).toFixed(1)+' '+y(q).toFixed(1);pen=1});return d}
/* Full chart, 60 s, now on the right. grid = [[value,label]…], series = [[key,colour,name]…], bands = [[from,to,word]…] written beside the line */
function chart(w,h,lo,hi,grid,series,bands){
  const top=8, bot=h-24, y=q=>bot-(bot-top)*(Math.min(hi,Math.max(lo,q))-lo)/(hi-lo), pw=w-(bands?88:64); // words and numbers sit beside the plot, never on it
  let b='';
  if(series.length==1){const a=hist(series[0][0]),i=a.findIndex(q=>q!=null);if(i>=0)b=`<path d="${pathOf(a,0,pw-6,y)}V${y(lo)}H${(pw-6)*i/(a.length-1)}Z" fill="${area}"/>`}
  b+=grid.map(([q])=>`<path d="M0 ${y(q)}H${bands?w:pw}" stroke="${C.line}"/>`).join('');
  if(bands)b+=bands.map(([a,z,l])=>txt(pw+8,(y(a)+y(z))/2+4.5,l,signal(strength())==l?`style="fill:${C.ink};font-weight:700"`:'')).join('');
  for(const [k,c] of series)b+=`<path d="${pathOf(hist(k),0,pw-6,y)}" fill="none" stroke="${c}" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round"/>${now(k)==null?'':`<circle cx="${pw-6}" cy="${y(now(k))}" r="5" fill="${c}"/>`}`;
  b+=series.map(([k,,n],i)=>n?txt(pw,y(now(k))+(i?-16:24),n,halo+' text-anchor="end"'):'').join('')+grid.map(([q,l])=>l?txt(pw+8,y(q)+4.5,l):'').join('');
  return svg(w,h,b+txt(0,h-4,'60 s ago')+txt(pw,h-4,'Now','text-anchor="end"'));
}
const room=(w,h)=>Math.min(h*.4-6,h-12-(w<200?80:64)); // height left under the words of a tile
function trace(k,lo,hi){return(w,h)=>{const y=q=>h-12-room(w,h)*(q-lo)/(hi-lo),a=hist(k,60),i=Math.max(0,a.findIndex(q=>q!=null)),d=pathOf(a,0,w,y);return svg(w,h,`<path d="${d}V${h}H${w*i/59}Z" fill="${area}"/><path d="${d}" fill="none" stroke="${C.ink}" stroke-width="2.5" stroke-linejoin="round"/>`)}}
/* A tape slides behind a fixed mark, like an altimeter. draw(px from the mark, is a numbered tick, number, colour) gives one tick. */
function tape(val,on,each,per,span,draw){let b='';for(let u=Math.ceil(val-span);u<=val+span;u++)if(u>=0)b+=draw((u-val)*per,u%each==0,u,on?C.tick:C.ghost);return b}
/* Acceleration: zero in the middle, braking to the left, speeding up to the right; the ends are 4 m/s² */
function ruler(w,h){const y=h-32,c=w/2,per=(c-12)/4,x=c+per*Math.max(-4,Math.min(4,raw('acc',T)));let b='';
  for(let i=-8;i<=8;i++)b+=`<path d="M${c+i*per/2} ${y}v${i%2?-6:-10}" stroke="${C.tick}" stroke-width="1.5"/>`;
  return svg(w,h,b+txt(12,h-12,'Braking')+txt(c,h-12,'0','text-anchor="middle"')+txt(w-12,h-12,'Speeding up','text-anchor="end"')
    +`<path d="M${c} ${y-5}H${x}" stroke="${area}" stroke-width="10"/><path d="M${x} ${y}v-22" stroke="${C.ink}" stroke-width="4" stroke-linecap="round"/>`)}
const arrow=(deg,k)=>`<path d="M0 -20L14 14L0 7L-14 14z" fill="${C.ink}" transform="rotate(${deg}) scale(${k})"/>`; // points where the phone moves
const G={
  lev(w,h){const [p,r]=tilt(),R=Math.min(w,h)/2-1,k=isLevel(),s=R*.1,m=R*.68;let x=r*s,y=-p*s;const l=Math.hypot(x,y);if(l>m){x*=m/l;y*=m/l}
    return svg(w,h,`<g transform="translate(${w/2} ${h/2})" fill="none" stroke="${C.tick}" stroke-width="1.5"><circle r="${R}"/><circle r="${R*.36}" stroke="${k?C.good:C.tick}"/><circle cx="${x}" cy="${y}" r="${R*.27}" fill="${k?C.good:C.ink}" stroke="none"/></g>`)},
  com(w,h){const R=Math.min(w,h)/2-1,hd=now('head'),n=R*.72,b=R*.2;let t='';
    for(let a=0;a<360;a+=R>50?15:30)t+=`<path d="M0 ${-R}V${-R+(a%90?4:7)}" stroke="${C.tick}" stroke-width="1.5" transform="rotate(${a-hd})"/>`;
    return svg(w,h,`<g transform="translate(${w/2} ${h/2})">${t}<g transform="rotate(${-hd})"><path d="M${-b} 0L0 ${-n}L${b} 0z" fill="${C.ink}"/><path d="M${-b} 0L0 ${n}L${b} 0z" fill="${C.ghost}"/></g></g>`)},
  mag:trace('mag',0,34), vib:trace('vib',0,3.2),
  mic(w,h){const n=Math.floor((w-24+3)/6),a=hist('mic',n),top=room(w,h);
    return svg(w,h,a.map((q,i)=>{const H=S.mic&&q!=null?Math.max(3,(q+33)/8.5*top):3;return`<rect x="${12+i*6}" y="${h-12-H}" width="3" height="${H}" rx="1.5" fill="${!S.mic?C.ghost:C.ink}"/>`}).join(''))},
  alt(w,h){const x=w-42,on=S.gps,top=56,m=(top+h)/2; // starts under the name
    return svg(w,h,tape(now('alt'),on,5,h/20,11,(d,big,u,c)=>{const y=m-d;return y<top?'':`<path d="M${x} ${y}h${big?-14:-8}" stroke="${c}" stroke-width="1.5"/>`+(on&&big&&y<h-16?txt(x+8,y+4.5,u):'')})+(on?`<path d="M${x} ${m}h-40" stroke="${C.ink}" stroke-width="4" stroke-linecap="round"/>`:''))},
  acc:ruler,
  /* cents from −50 to +50, the middle is in tune */
  tun(w,h){const c=w/2,y=h-12,per=(w-24)/100,on=S.mic&&cents(T)!=null,x=c+per*Math.max(-50,Math.min(50,cents(T)));let b='';
    for(let i=-50;i<=50;i+=10)b+=`<path d="M${c+i*per} ${y}v${i%50?-6:-12}" stroke="${S.mic?C.tick:C.ghost}" stroke-width="1.5"/>`;
    return svg(w,h,(S.mic?`<rect x="${c-5*per}" y="${y-22}" width="${10*per}" height="22" rx="2" fill="${C.zone}"/>`:'')+b+(on?`<path d="M${x} ${y-2}v-20" stroke="${C.ink}" stroke-width="4" stroke-linecap="round"/>`:''))},
  /* in a low tile it stands beside the latitude, which is never as long as the longitude */
  loc(w,h){return svg(w,h,`<g transform="translate(${w-28} ${h<130?44:h-28})"><circle r="15.25" fill="none" stroke="${S.gps?C.tick:C.ghost}" stroke-width="1.5"/>${S.gps?arrow(now('head'),.5):''}</g>`)},
  ...BIG // the large ones of the tool screens, from instruments.js
};
function freq(w,h){let b='';const n=25,g=4,bw=(w-g*(n-1))/n;for(let i=0;i<n;i++){const f=i*2+2,m=.06+.88*Math.exp(-(((f-18)/4)**2))+.05*Math.sin(i*3)**2,H=(h-34)*m;
  b+=`<rect x="${i*(bw+g)}" y="${h-24-H}" width="${bw}" height="${H}" rx="2" fill="${f==18?C.ink:C.tick}"/>`}
  return svg(w,h,b+[2,10,18,26,34,42,50].map(f=>txt(f==50?w:f==2?0:(f/2-1)*(bw+g)+bw/2,h-4,f==50?'50 Hz':f,`text-anchor="${f==50?'end':f==2?'start':'middle'}"`)).join(''))}
/* Raw sensor chart scales itself to the recent range */
const rawG=k=>(w,h)=>{
  if(k=='op')return chart(w,h,0,6,[[1,'Roll'],[5,'Pitch']],[['op',C.ink],['or',C.ink]]);
  const a=seen(k),lo=Math.min(...a),hi=Math.max(...a),d={gyro:3,g:2}[k]||1,f=q=>q.toFixed(d).replace('-','−');return chart(w,h,lo,hi,[[lo,f(lo)],[hi,f(hi)]],[[k,C.ink]])};

/* Concert sign: letters become lamps by sampling small text */
const SEG={A:'abcefg',B:'cdefg',C:'adef',D:'bcdeg',E:'adefg',F:'aefg',G:'acdef',H:'bcefg',I:'bc',J:'bcde',K:'bcefg',L:'def',M:'abcefi',N:'abcef',O:'abcdef',P:'abefg',Q:'abcfg',R:'eg',S:'acdfg',T:'defg',U:'bcdef',V:'bcdef',W:'bcdefi',X:'bcefg',Y:'bcdfg',Z:'abdeg',
 0:'abcdef',1:'bc',2:'abdeg',3:'abcdg',4:'bcfg',5:'acdfg',6:'acdefg',7:'abc',8:'abcdefg',9:'abcdfg','-':'g'};
function sign(cv){
  const w=cv.clientWidth,h=cv.clientHeight,d=devicePixelRatio; if(!w)return; cv.width=w*d;cv.height=h*d;
  const x=cv.getContext('2d');x.scale(d,d);
  const mini=cv.dataset.sign=='tile'; // the small sign on the Light page, always as lamps
  let W=w,H=h; if(cv.dataset.sign=='full'&&h>w){x.translate(w,0);x.rotate(Math.PI/2);W=h;H=w}
  const text=S.text||' ',ink=S.ink,style=mini?'LED':S.style,F='system-ui,sans-serif',fit=W*.9*Math.min(1,.4+S.size/133);
  const M=document.createElement('canvas').getContext('2d',{willReadFrequently:true});
  if(style=='Normal'||style=='Neon'){
    x.font=`700 100px ${F}`;let s=Math.min(100*fit/x.measureText(text).width,H*.6);x.font=`700 ${s}px ${F}`;x.textAlign='center';x.textBaseline='middle';
    if(style=='Normal'){x.fillStyle=ink;x.fillText(text,W/2,H/2)}
    else{x.strokeStyle=ink;x.lineWidth=Math.max(1.5,s/22);x.lineJoin='round';x.shadowColor=ink;x.shadowBlur=s/3;x.strokeText(text,W/2,H/2);x.shadowBlur=s/9;x.strokeText(text,W/2,H/2);
      if(/\p{Extended_Pictographic}/u.test(text)){x.shadowBlur=0;x.fillStyle='transparent';x.fillText(text,W/2,H/2)}}
    return}
  if(style=='7-segment'){
    const ch=[...text.toUpperCase()].filter(c=>c!='\ufe0f'),u=Math.min(fit/(ch.length*1.3),H*.3),t=u*.17;let X=(W-u*(ch.length*1.3-.3))/2;const Y=H/2-u;
    x.lineWidth=t;x.lineCap='round';
    const P={a:[0,0,1,0],b:[1,0,1,1],c:[1,1,1,2],d:[0,2,1,2],e:[0,1,0,2],f:[0,0,0,1],g:[0,1,1,1],i:[.5,.3,.5,1.7]},gap=t*.75;
    for(const c of ch){ if(c!=' '){ if(!SEG[c]){x.font=`${u*1.2}px ${F}`;x.textAlign='center';x.textBaseline='middle';x.fillStyle=ink;x.fillText(c,X+u/2,Y+u)}
      else for(const [k,[a,b,e,f]] of Object.entries(P)){const on=SEG[c].includes(k);if(k=='i'&&!on)continue;x.strokeStyle=on?ink:'#1d1d1d';const hz=b==f;
        x.beginPath();x.moveTo(X+a*u+(hz?gap:0),Y+b*u+(hz?0:gap));x.lineTo(X+e*u-(hz?gap:0),Y+f*u-(hz?0:gap));x.stroke()}} X+=u*1.3}
    return}
  const R=mini?11:{LED:20,Pixel:12,Bulb:14}[style];M.font=`700 ${R}px ${F}`;
  const tw=Math.ceil(M.measureText(text).width)+2;M.canvas.width=tw;M.canvas.height=R+6;M.font=`700 ${R}px ${F}`;M.textBaseline='middle';M.fillStyle='#fff';M.fillText(text,1,(R+6)/2+1);
  const p=M.getImageData(0,0,tw,R+6).data,c=mini?Math.min(W/tw,H/(R+3)):Math.min(fit/tw,H*.7/(R+6)),cols=Math.floor(W/c),rows=Math.floor(H/c),ox=(W-cols*c)/2,oy=(H-rows*c)/2,sx=mini?cols-tw:Math.floor((cols-tw)/2),sy=Math.floor((rows-R-6)/2);
  for(let j=0;j<rows;j++)for(let i=0;i<cols;i++){const a=i-sx,b=j-sy,q=(b*tw+a)*4,lit=a>=0&&a<tw&&b>=0&&b<R+6&&p[q+3]>110;
    if(!lit&&(style=='Pixel'||mini))continue;
    const own=lit&&Math.max(p[q],p[q+1],p[q+2])-Math.min(p[q],p[q+1],p[q+2])>40; // an emoji keeps its own colour
    x.fillStyle=!lit?'#1c1c1c':own?`rgb(${p[q]},${p[q+1]},${p[q+2]})`:ink;
    const X=ox+i*c,Y=oy+j*c; if(style=='Pixel')x.fillRect(X,Y,c+.3,c+.3);else{x.beginPath();x.arc(X+c/2,Y+c/2,c*(style=='Bulb'?.46:.4),0,7);x.fill()}}
}

/* ---------- parts ---------- */
const range=(k,lo,hi,step,label,cls='')=>`<input type="range" class="${cls}" data-range="${k}" min="${lo}" max="${hi}" step="${step}" value="${S[k]}" aria-label="${label}" style="--p:${(S[k]-lo)/(hi-lo)*100}%">`;
const said=k=>k!='sens'?S[k]:S[k]<40?'Low':S[k]<70?'Medium':'High';
const slide=(name,k,lo,hi,step,label,u='')=>`<div class="opt"><span>${name}</span>${range(k,lo,hi,step,label)}<span data-r="${k}">${said(k)}${u}</span></div>`;
const radio=(k,val,label,name='')=>`<button role="radio" data-set="${k}" data-val="${val}" aria-checked="${String(S[k])===String(val)}" ${name&&`aria-label="${name}"`}>${label}</button>`;
const g=(n,c='g')=>`<div class="${c}" data-g="${n}"></div>`;
const facts=(a,c='',n=a.length)=>`<dl class="facts ${c}" style="--n:${n}">${a.map(([k,x])=>`<div><dt>${k}</dt><dd>${x}</dd></div>`).join('')}</dl>`;

/* ---------- page 1: light ---------- */
const MODES=[['normal','Normal','Light'],['strobe','Strobe','Strobe'],['sos','SOS','SOS'],['red','Red','Red light'],['screen','Screen','Screen light']];
const lightName=()=>MODES.find(m=>m[0]==S.mode)[2];
const fills=()=>S.mode=='red'||S.mode=='screen';
const hue=h=>`hsl(${h} 100% 76%)`; // light enough for dark text on the Start button
const lamp=m=>`--lamp:${m=='red'?'var(--color-red-text)':m!='screen'?'var(--color-light)':S.custom?hue(S.hue):S.color}`; // the colour of the light a mode makes
const COL=[['#ffffff','White'],['#ffd9a0','Warm'],['#cfe3ff','Cool'],['#ffb3cf','Pink']];
const swatches=(list,cur,custom,act,h)=>list.map(([c,n])=>`<button class="sw" role="radio" aria-label="${n}" aria-checked="${!custom&&cur==c}" data-do="${act}" data-val="${c}" style="--c:${c}"></button>`).join('')+
  `<button class="sw own" role="radio" aria-label="Custom colour" aria-checked="${custom}" data-do="${act}Custom" style="--c:${hue(h)}">${ic('add','s')}</button>`;
const colourRow=()=>`<div class="opt" style="grid-template-columns:88px 1fr"><span>Colour</span><div class="seg" role="radiogroup" aria-label="Screen colour">${swatches(COL,S.color,S.custom,'colour',S.hue)}</div></div>`;
const brightRow=()=>slide('Brightness','bright',20,100,10,'Brightness',' %');
const autoRow=()=>`<button class="auto" data-do="autoOff"><span>Auto-off</span><span>${S.auto?S.auto+' min':'Off'}</span>${ic('more','s')}</button>`;
/* one row for the chosen mode. Screen light shows its colour here; its brightness is on the lit screen, where you can see it */
const slot=()=>({strobe:()=>slide('Flashes','hz',1,20,1,'Flashes per second',' Hz'),
  sos:()=>`<div class="opt" style="grid-template-columns:88px 1fr 56px"><label for="sos">Message</label><input type="text" id="sos" maxlength="40" value="${esc(S.sos)}"><button class="link" data-do="sosReset" aria-label="Reset message to SOS" ${S.sos=='SOS'?'hidden':''}>Reset</button></div>`,
  red:brightRow, screen:colourRow})[S.mode]?.()||'';
const fresh=()=>performance.now()-(S.flip??-1e9)<700?'go':''; // the light was just turned on or off, so its icon moves
const disc=()=>`<button class="disc ${fresh()}" style="${lamp(S.mode)}" data-do="power" aria-pressed="${S.on}" aria-label="${lightName()}">${lampIcon(S.mode,S.on)}<span class="state">${S.on?`<b>On</b>${S.auto?v('left'):''}`:'Off'}</span></button>`;
const tile=(k,body,pic='',go=k)=>`<button class="tile c-${k}" data-go="${go}">${pic&&g(pic)}${name(k)}${body}</button>`;
const verdict=()=>isLevel()?`<span class="ok">${ic('ok','s')}Level</span>`:'Not level';
const light=()=>`<h2>Light</h2><div class="glance">${tile('level',`<span class="val">${v('lev')}°</span><span class="label" data-level>${verdict()}</span>`,'lev')}${tile('compass',`<span class="val">${v('head')}°</span><span class="label">${v('dir')}</span>`,'com')}
  ${tile('concert','<canvas data-sign="tile"></canvas>')}</div>
  <div class="hero">${disc()}</div>
  <div class="slot">${slot()}</div>
  <div class="choice modes" role="radiogroup" aria-label="Light mode">${MODES.filter(m=>torch||m[0]=='red'||m[0]=='screen').map(m=>radio('mode',m[0],`<span style="${lamp(m[0])}">${m[0]=='sos'?ic('sos'):lampIcon(m[0],false)}</span>`+m[1],m[2])).join('')}</div>${torch?'':'<div class="no-torch label">No torch on this device</div>'}
  ${autoRow()}`;

/* ---------- page 2: sensors ---------- */
const offmark=i=>`<span class="offmark">${ic(i,'s')}Tap to turn on</span>`;
/* Sensor check: name, icon, colour of the tool that uses the sensor, what the number means, the number, chart, permission */
const CHECK=[
  ['Battery','battery','',()=>S.low?`<span class="low-battery">${ic('low','s')}Low</span>`:'Not charging',()=>S.low?'12 %':'82 %'],['Total magnetic field','magnetic','magnetic',()=>v('usual'),()=>v('field'),'field'],['Sound pitch','tuner','tuner',()=>v('tone'),()=>v('hz'),'hz','mic'],
  ['GPS','gps','location',()=>v('fixword'),()=>'±'+v('fix'),'gps','gps'],['Acceleration','acceleration','acceleration',()=>v('still'),()=>v('grav'),'g'],['Orientation','rotation','level',()=>v('lying'),()=>v('ori'),'op'],['Gyroscope','gyro','',()=>v('turn'),()=>v('gyro'),'gyro'],['Proximity','near','',()=>S.near,()=>''],['Pressure','pressure','altitude',()=>'Steady',()=>v('hpa'),'hpa']];
const PLACE=[['GPS altitude',v('altm')],['Latitude',v('lat')],['Longitude',v('lon')]];
/* A sensor works when a reading has come from it. One this phone does not have is not counted. */
const stateOf=([,icon,,,,,need])=>S.lacks.includes(icon)?'none':need&&!S[need]?'off':icon=='near'&&!S.near?'wait':'ok';
const count=s=>CHECK.filter(c=>stateOf(c)==s).length;
const works=()=>`${count('ok')} of ${CHECK.length-count('none')}`;
const checkRow=(c,i)=>{const [n,icon,tool,word,val,k,need]=c,s=stateOf(c),o=S.open===i,ok=s=='ok';
  const body=`<span class="chip">${ic(icon)}</span><span class="two"><b>${n}</b><span class="label">${ok?`<span class="ok">${ic('ok')}</span>${word()}`:{off:'Off',wait:'Cover the top of the screen',none:'Not on this device'}[s]}</span></span>`;
  const row=s=='off'?`<button class="row" data-do="enable" data-val="${need}" aria-label="Enable ${n}">${body}<span class="enable">Enable</span></button>`
    :!ok||!k?`<div class="row">${body}<span class="muted">${ok?val():''}</span><span class="none"></span></div>`
    :`<button class="row" data-do="open" data-val="${i}" aria-expanded="${o}">${body}<span class="muted">${val()}</span>${ic('more','s',o?'transform:rotate(180deg)':'')}</button>`;
  return`<li class="s-${s} ${tool&&'c-'+tool}">${row}${ok&&o?`<div class="more" ${k=='gps'?'style="height:auto"':''}>${k=='gps'?facts(PLACE):g('raw:'+k,'box')}</div>`:''}</li>`};
const rest=()=>[['off','off'],['wait','to test'],['none','not on this device']].filter(([s])=>count(s)).map(([s,l])=>`${count(s)} ${l}`).join(', ')||`<span class="ok">${ic('ok','s')}Every sensor gave a reading</span>`;
const check=()=>`<div class="tool check c-check">${bar('check')}<div class="answer"><div class="num"><b>${works()}</b><u>work</u></div><div class="word muted">${rest()}</div></div><ul>${CHECK.map(checkRow).join('')}</ul></div>`;
const val=(k,u)=>`<span class="val">${v(k)}<small>${u}</small></span>`;
const sensors=()=>`<div class="head"><h2>Sensors</h2><button class="ib" data-do="about" aria-label="About AniniTools">${ic('info')}</button></div><div class="tiles">
  ${tile('magnetic',val('mag','µT change'),'mag')}
  ${tile('mic',S.mic?val('mic','dBFS'):offmark('micoff'),'mic',S.mic?'mic':'mic-gate')}
  ${tile('altitude',S.gps?val('alt','m'):offmark('gpsoff'),'alt')}
  ${tile('tuner',!S.mic?offmark('micoff'):tuned()=='none'?'<span class="val">No tone</span>':`<span class="val">A4<small>${v('cents')}</small></span>`,'tun')}
  ${tile('vibration',val('vib','m/s²'),'vib')}
  ${tile('location',S.gps?`<span class="place">${v('lat')}<br>${v('lon')}</span><span class="label">${v('altm')} high</span>`:offmark('gpsoff'),'loc')}
  ${tile('acceleration',`<span class="pair">${val('accel','m/s²')}<span class="label">${S.gps?v('kmh')+' km/h':'Speed off'}</span></span>`,'acc')}
  ${tile('check',`<span class="label">${works()} work${count('off')?`, ${count('off')} off`:count('wait')?'':`<span class="ok">${ic('ok')}</span>`}</span>`)}</div>`;

/* ---------- tools: bar, answer, instrument, facts, controls, actions ---------- */
const bar=(k,info=true)=>`<header class="bar"><button class="ib" data-do="back" aria-label="Back">${ic('back')}</button><h1>${name(k)}</h1>${info?`<button class="ib" data-do="info" aria-label="About ${NAME[k]}">${ic('info')}</button>`:''}<button class="ib lamp ${fresh()}" data-do="power" aria-label="Light" aria-pressed="${S.on}">${lampIcon('normal',S.on)}</button></header>`;
const num=(k,widest,u,word)=>`<div class="num"><b><span class="ghost" aria-hidden="true">${widest}</span><span>${v(k)}</span></b><u class="${u=='°'?'deg':''}">${u}</u></div><div class="word">${word}</div>`;
const quiet=s=>`<span class="muted">${s}</span>`;
const tabs=(k,a)=>`<div class="choice tabs" role="radiogroup" aria-label="Chart">${a.map((n,i)=>`<button role="radio" aria-checked="${(S.view[k]||0)==i}" data-do="view" data-val="${i}">${n}</button>`).join('')}</div>`;
const act=(label,run,c='')=>`<button class="act ${c}" data-do="${run}">${label}</button>`;
const RESET=act('Reset','reset','quiet'), calib=(run,l='Calibrate')=>act(S.done?'Calibrated':l,run,'main'), band=k=>`<span class="band">${v(k)}</span>`;
const tool=(k,o)=>`<div class="tool c-${k} ${performance.now()-woke<700?'go':''}">${bar(k)}<div class="answer">${o.answer}</div>
  <div class="inst ${o.round?'':'plot'}" role="img" aria-label="${NAME[k]}">${g(o.g)}</div>${o.cap||''}
  <div class="low">${o.facts}${o.acts?`<div class="side">${o.ctl?`<div class="ctl">${o.ctl}</div>`:''}<div class="acts">${o.acts}</div></div>`:''}</div></div>`;
const TUNE={none:()=>quiet('Play one note'),ok:()=>`<span class="ok">${ic('ok')}In tune</span> `+quiet(v('cents')),low:()=>'<span class="band">Too low</span> '+quiet(v('cents')),high:()=>'<span class="band">Too high</span> '+quiet(v('cents'))};
const TOOLS={
  location:()=>({g:'location',answer:`<div class="coords">${v('lat5')}<span>N</span>${v('lon5')}<span>E</span></div><div class="word">${now('fix')<=10?`<span class="ok">${ic('ok')}Accurate</span>`:band('fixword')} ${quiet('within '+v('fix'))}</div>`,
    facts:facts([['Height',v('altm')],['Speed',v('kmh')+' km/h'],['Moving',v('dir')]]),acts:act(S.done?`${ic('ok','s')}Copied`:'Copy','copy','main')}),
  tuner:()=>{const t=tuned();return{g:'tuner',answer:`<div class="num ${t=='ok'?'good':''}">${t=='none'?'<b class="none">No tone</b>':'<b>A</b><u>4</u>'}</div><div class="word">${TUNE[t]()}</div>`,
    facts:facts([['Frequency',v('hz')],['In tune at',t=='none'?'–':'440.0 Hz']]),acts:''}},
  magnetic:()=>({g:'magnetic',answer:num('mag','88.8','µT change',`${band('str')} ${quiet(v('pct'))}`),
    facts:facts([['Total',v('field')],['Baseline',v('base')],['Highest change',v('magmax')]]),acts:RESET+calib('calMag'),
    ctl:slide('Sensitivity','sens',10,100,5,'Sensitivity')+`<button class="sr" role="switch" data-do="toggle" data-val="alert" aria-checked="${S.alert}">Sound and vibration</button>`}),
  level:()=>{const zeroed=S.zp||S.zr;return{g:'bubble',round:true,answer:num('lev','8.8','°',`<span data-level>${verdict()}</span>`),cap:`<div class="cap label">${zeroed?'Calibrated':''}</div>`,
    facts:facts([['Pitch',v('pitch')],['Roll',v('roll')]],'big'),acts:(zeroed&&!S.done?RESET:'')+calib('calLevel')}},
  mic:()=>({g:'micro',answer:num('mic','−88.8','dBFS',v('note')),facts:facts([['Average',v('micavg')],['Recent peak',v('micpk')]]),acts:RESET}),
  compass:()=>({g:'compass',round:true,answer:num('head','888','°',v('dir')),cap:`<div class="cap label">From magnetic north</div>`,
    facts:S.gps?facts([PLACE[1],PLACE[2],PLACE[0]]):'',acts:calib('calCompass')}),
  altitude:()=>({g:'altitude',answer:num('alt','88.8','m',v('ft')+' '+quiet('from GPS')),facts:facts([['Barometer',v('baro')],['Difference',v('diff')],['Pressure',v('hpa')]]),
    ctl:`<button class="link-row" data-do="altMore"><span>Pressure and heights</span><span class="muted">Steady</span>${ic('next','s')}</button>`,acts:RESET+calib('calAlt','Match GPS')}),
  vibration:()=>({g:'vibration',cap:tabs('vibration',['Rings','History','Frequency']),answer:num('vib','8.88','m/s²',band('shake')),facts:facts([['Average',v('vibavg')],['Peak',v('vibpk')],['Frequency','About 18 Hz']]),acts:RESET}),
  acceleration:()=>({g:'acceleration',cap:accTabs(),acts:RESET,...(S.view.acceleration?
    {answer:num('kmh','88.8','km/h',quiet('GPS ready')),facts:facts([['Top speed',v('top')],['GPS speed',v('ms')]])}:
    {answer:num('accel','8.88','m/s²',band('move')),facts:facts([['Peak acceleration',v('pacc')],['Peak braking',v('pbrk')]])})})
};
const accTabs=()=>tabs('acceleration',['Acceleration','Speed']);
const GATES={mic:['micoff','Microphone is off','Audio stays on this device.','Enable microphone'],gps:['gpsoff','Location is off','Height and speed come from GPS.','Enable location']};
const gate=(k,tool,cap='')=>{let [i,h,p,b]=GATES[k];if(tool=='location')p='Your position stays on this device.';return`<div class="tool gate c-${tool}">${bar(tool)}<div class="answer"><h2>${h}</h2></div><div class="inst">${ic(i,'xl')}</div><p>${p}</p>${cap}
  <div class="acts"><button class="act main" data-do="enable" data-val="${k}">${b}</button><button class="link" data-do="settings">Open app settings</button></div></div>`};

/* ---------- Concert and the lit screen ---------- */
const STY=['Normal','LED','Neon','7-segment','Pixel','Bulb'], INKS=[['#ffffff','White'],['#ff5a4f','Red'],['#ff9d3c','Orange'],['#ffe14d','Yellow'],['#5fe08a','Green'],['#55d6f0','Cyan'],['#6f9bff','Blue'],['#ff7bc4','Pink']];
const concert=()=>`<div class="tool concert c-concert">${bar('concert',false)}<div class="stage"><canvas class="g" data-sign="stage" role="img" aria-label="Preview"></canvas></div>
  <input type="text" id="msg" aria-label="Message" maxlength="60" value="${esc(S.text)}">
  <div class="choice styles" role="radiogroup" aria-label="Style">${STY.map(s=>radio('style',s,s)).join('')}</div>
  <div class="cols" role="radiogroup" aria-label="Colour">${swatches(INKS,S.ink,S.inkCustom,'ink',S.inkHue)}</div>
  <button class="link-row" data-do="templates"><span>Templates</span>${ic('next','s')}</button><button class="link-row" data-do="advanced"><span>Motion and size</span>${ic('next','s')}</button>
  <button class="act main" data-go="stage">Start</button></div>`;
const stage=()=>`<div class="full"><canvas data-sign="full" role="img" aria-label="${esc(S.text)}"></canvas><button class="act" data-do="back">Stop</button></div>`;
const litColour=()=>`color-mix(in srgb,${S.mode=='red'?'var(--color-red-light)':S.custom?hue(S.hue):S.color} ${S.bright}%,#000)`;
const lit=()=>{const r=$('.light .disc').getBoundingClientRect(); // same height as on the Light page, so the finger does not move
  return`<div class="lit" style="--c:${litColour()}"><button class="disc" data-do="power" aria-pressed="true" style="left:50%;top:${r.top+r.height/2}px">${lampIcon(S.mode,true)}<span>Turn off</span><span class="label">${S.auto?v('left'):''}</span></button>
  ${S.panel?`<section class="panel" aria-label="${lightName()} options"><button class="close" data-do="panel" aria-label="Close ${lightName()} options"><span>${lightName()}</span>${ic('more')}</button>${S.mode=='screen'?colourRow():''}${brightRow()}${autoRow()}</section>`:`<button class="ib tune" data-do="panel" aria-label="${lightName()} options">${ic('tune')}</button>`}</div>`};

/* ---------- info text and sheets ---------- */
const MICNOTE='This is the strength of the microphone signal in dBFS. 0 is the highest it can record.', NOTSPL='It is not sound pressure. Do not use it to judge if a sound is safe for your hearing.';
const INFO={
  location:['Copy puts both numbers on the clipboard. Paste them in a map app to see the place, or read them to someone.','The circle shows how sure the phone is. You are most likely inside it, not always at its centre. The arrow shows where you move, not where the phone points. North is up.'],
  tuner:['Play one note at a time, near the phone. 100 cents is the step from one note to the next. Within 5 cents counts as in tune.','This is a guide, tuned to A4 = 440 Hz. Noise and very low notes can mislead it.'],
  check:['Works means a reading came from the sensor. It does not mean the number is exact.','For Proximity, cover the top of the screen with your hand. If nothing changes, the phone may not have this sensor.','Total magnetic field is normally 25 to 65 µT. Acceleration is about 9.8 m/s² at rest, because it includes gravity.'],
  magnetic:['Hold the phone still and tap Calibrate. Then move it slowly. The number is the change from that point.','It shows changes in the magnetic field. It cannot tell you what causes them. Reset clears the highest change and the history.'],
  level:['Lay the phone flat on the surface. Pitch is front to back. Roll is side to side.','Tap Calibrate on a surface you know is level.'],
  mic:[MICNOTE,NOTSPL],
  compass:['Hold the phone flat until the dot is in the ring. The heading is from magnetic north, not true north.','If the heading is wrong, tap Calibrate and move the phone in a figure 8.'],
  altitude:['GPS gives height from satellites. The barometer gives height from air pressure, so it reacts faster but changes with the weather.','Match GPS sets the barometer to the GPS height.'],
  vibration:['Under 0.5 is still. 0.5 to 1.5 is light. 1.5 to 4 is moderate. Above 4 is strong, in m/s².','Put the phone flat on the machine, without a case. The frequency is an estimate.'],
  acceleration:['Fix the phone in place. Speed comes from GPS and needs open sky. Do not use it while you drive.','Walking is about 5 km/h, cycling 20, a city car 50. Normal braking is 2 to 3 m/s². Hard braking is above 6.']
};
const dlg=$('#dlg');
const sheet=(h,close='Done')=>{const t=toolOf(route);dlg.className=NAME[t]?'c-'+t:'';dlg.innerHTML=h+act(close,'close');if(!dlg.open)dlg.showModal();dlg.scrollTop=0};
const mix=k=>sheet(`<h2>Custom colour</h2><div class="mix" style="--c:${hue(S[k])}"><span></span>${range(k,0,360,1,'Custom colour','hue')}</div>`);
/* Title of a sheet that took the place of About. Its arrow and Escape go back there. */
const under=t=>`<div class="back-title"><button class="ib" data-do="about" aria-label="Back to AniniTools">${ic('back')}</button><h2>${t}</h2></div>`;
/* The first section only; the app shows the full text of assets/privacy */
const POLICY={en:['Your choice','Optional use and crash reports are off until you turn on Share optional app reports in Privacy & data. Every tool works with reports off. You can turn reports off in the same place at any time. Turning them off stops future reports and requests removal of pending crash reports from this device. It does not delete reports already sent to Google.'],
  ms:['Pilihan anda','Laporan penggunaan dan kerosakan pilihan dimatikan sehingga anda menghidupkan Share optional app reports dalam Privacy & data. Semua alat boleh digunakan apabila laporan dimatikan. Anda boleh mematikannya semula di tempat yang sama pada bila-bila masa.']};
const SHEETS={
  autoOff:()=>sheet(`<h2>Auto-off</h2><div role="radiogroup" aria-label="Auto-off">${[0,5,10,15,30].map(m=>`<button class="pick" role="radio" data-do="auto" data-val="${m}" aria-checked="${S.auto==m}">${m?m+' min':'Off'}${S.auto==m?ic('ok'):''}</button>`).join('')}</div>`),
  info:()=>{const k=toolOf(route);sheet(`<h2>${name(k,'')}</h2>`+INFO[k].map(x=>`<p>${x}</p>`).join(''))},
  about:()=>sheet(`<h2>AniniTools</h2><h3 class="label">Privacy &amp; data</h3><button class="sr" role="switch" data-do="share" aria-checked="${S.share}" ${S.saving?'aria-disabled="true"':''}>Share optional app reports</button>
    <div class="why ${S.failed?'bad':''}" role="status">${S.saving?'Saving your choice':S.failed?ic('error')+'Could not change this. Try again.':'Helps us find faults. All tools work without it.'}</div>
    <button class="link-row" data-do="shared"><span>What is shared</span>${ic('next','s')}</button><button class="link-row" data-do="policy"><span>Privacy policy</span>${ic('next','s')}</button>
    <h3 class="label">App</h3><div class="link-row mail"><span>Support</span><span class="muted">aniniwtf@gmail.com</span></div><div class="link-row"><span>Version</span><span class="muted">1.1.10</span></div>`),
  shared:()=>sheet(under('What is shared')+`<div class="scroll" tabindex="0" role="region" aria-label="What is shared"><p>If on, Google receives screen use, app and device IDs, device details, approximate location from your internet address, and crash reports. We use these to understand use and fix faults. This does not send your microphone audio, GPS coordinates, messages or favorites.</p>
    <p>Turn this off here at any time to stop future reports. This does not erase reports already sent to Google.</p></div>`),
  policy:()=>{const [h,p]=POLICY[S.lang];sheet(under('Privacy policy')+`<div class="choice" role="radiogroup" aria-label="Language">${radio('lang','en','English')}${radio('lang','ms','Bahasa Malaysia')}</div><div class="scroll" tabindex="0" role="region" aria-label="Policy text" lang="${S.lang}"><h3>${h}</h3><p>${p}</p></div>`)},
  settings:()=>sheet('<h2>App settings</h2><p>The app opens the phone settings here. Turn the permission on there, then come back.</p>'),
  altMore:()=>sheet(`<h2>Pressure and heights</h2>${facts([['Trend','Steady'],['Forecast','No change'],['Pressure','1004.8 hPa']])}
    <div class="opt" style="grid-template-columns:88px 1fr 96px"><span>Sea level</span>${range('sea',950,1050,.1,'Sea level pressure')}<span data-r="sea">${S.sea} hPa</span></div>
    ${facts([PLACE[1],PLACE[2]])}<h2>Reference heights</h2>${facts([['Petronas Towers','452 m'],['Mount Kinabalu','4,095 m'],['Everest','8,849 m']])}`),
  templates:()=>{const t=['I ❤️ MUSIC','ENCORE','LOUDER','ONE MORE SONG','HAPPY BIRTHDAY'].sort((a,b)=>S.fav.includes(b)-S.fav.includes(a));
    sheet('<h2>Templates</h2>'+t.map(x=>`<div class="tpl"><button data-do="useTpl" data-val="${esc(x)}">${esc(x)}</button><button class="ib" data-do="fav" data-val="${esc(x)}" aria-pressed="${S.fav.includes(x)}" aria-label="Favourite ${esc(x)}">${ic(S.fav.includes(x)?'star':'star0')}</button></div>`).join(''))},
  advanced:()=>sheet(`<h2>Motion and size</h2>${slide('Scroll','speed',0,100,10,'Scroll speed')}${slide('Size','size',20,100,10,'Text size')}
    <div class="opt" style="grid-template-columns:88px 1fr"><span>Effect</span><div class="choice" role="radiogroup" aria-label="Effect">${['None','Pulse','Flash'].map(e=>radio('effect',e,e)).join('')}</div></div><button class="sr" role="switch" data-do="beat" aria-checked="${S.beat}">Follow the beat</button>`)
};

/* ---------- the two pages: swipe, or tap the switch ---------- */
const home=$('#home'), pager=$('#pager'), sw=$('#switch'), over=$('#over'), pages=$$('.page');
let page=0;
const toPage=(n,smooth=true)=>pager.scrollTo({left:n*pager.clientWidth,behavior:smooth&&!still&&!calm?'smooth':'instant'});
function markPage(){ // the page off screen is out of reach for keys and screen readers
  $$('button',sw).forEach((b,i)=>i==page?b.setAttribute('aria-current','page'):b.removeAttribute('aria-current'));
  pages.forEach((p,i)=>p.inert=!wide()&&i!=page);
}
pager.addEventListener('scroll',()=>{if(wide())return;const at=pager.scrollLeft/pager.clientWidth,n=Math.round(at);sw.style.setProperty('--at',at);
  if(n!=page){page=n;markPage();if(!over.innerHTML){route=baseRoute();history.replaceState({app:1},'','#'+route)}}});
const baseRoute=()=>['home','sensors'][page];
/* A finger scrolls by itself; this gives a mouse the same swipe. */
let drag=null, moved=false;
addEventListener('pointerdown',e=>{moved=false;if(e.pointerType=='mouse'&&!wide()&&pager.contains(e.target)&&e.target.tagName!='INPUT')drag={x:e.clientX,from:page}});
addEventListener('pointermove',e=>{if(!drag)return;const d=e.clientX-drag.x;if(!moved&&Math.abs(d)<8)return;moved=true;pager.style.scrollSnapType='none';pager.scrollLeft=drag.from*pager.clientWidth-d});
addEventListener('pointerup',e=>{const d=drag;drag=null;if(!d||!moved)return;const dx=e.clientX-d.x,n=Math.abs(dx)>60?d.from-Math.sign(dx):d.from;
  toPage(Math.max(0,Math.min(1,n)));setTimeout(()=>{pager.style.scrollSnapType=''},still||calm?0:400)});

/* ---------- routes ---------- */
let route=location.hash.slice(1)||'home';
const isLit=r=>r=='screen-light'||r=='red-light';
function enter(h){ // the state a typed link must load
  S.panel=false;S.on=['light-on','screen-light','red-light'].includes(h);S.left=582;
  if(S.on)S.mode={'light-on':'strobe','screen-light':'screen','red-light':'red'}[h];
  if(h=='level-ok'){S.pitch=.2;S.roll=.1}else{S.pitch=5;S.roll=1}
  S.mic=!['sensors-off','mic-gate','tuner-off'].includes(h);S.gps=!['sensors-off','location-off'].includes(h);
  S.quiet=h=='tuner-quiet';S.cents=h=='tuner-low'?-23:2;S.lacks=h=='check-missing'?['gyro','pressure']:[];
  const onSensors=h.startsWith('sensors')||['magnetic','mic','altitude','tuner','vibration','location','acceleration','check'].includes(toolOf(h));
  draw();toPage(+onSensors,false);page=+onSensors;markPage();
}
function overHtml(r){
  const k=toolOf(r);
  if((k=='mic'||k=='tuner')&&!S.mic)return gate('mic',k);
  if((k=='altitude'||k=='location')&&!S.gps)return gate('gps',k);
  if(k=='check')return check();
  if(r=='acceleration'&&!S.gps&&S.view[r])return gate('gps',r,accTabs()); // only its Speed tab needs GPS
  if(r=='concert')return concert(); if(r=='stage')return stage(); if(isLit(r))return lit();
  return TOOLS[k]?tool(k,TOOLS[k]()):'';
}
let drawn='';
function draw(){
  const key=document.activeElement?.dataset, sel=key&&['do','set','go'].filter(k=>key[k]).map(k=>`[data-${k}="${key[k]}"]`).join('')+(key.val?`[data-val="${CSS.escape(key.val)}"]`:'');
  document.body.classList.toggle('night',route=='red-light'); document.body.style.setProperty('--sign',S.ink);
  pages[0].innerHTML=light(); pages[1].innerHTML=sensors();
  const b=sw.firstElementChild; b.textContent=S.on?'Light on':'Light'; b.classList.toggle('on',S.on);
  over.className=TOOLS[toolOf(route)]?'c-'+toolOf(route):''; // a tool fills the screen with its colour
  over.innerHTML=overHtml(route); home.inert=!!over.innerHTML; if(drawn!=route)over.scrollTop=0; drawn=route;
  if(sel)$$(sel).find(e=>!e.closest('[inert]'))?.focus({preventScroll:true});
  live(); $$('[data-sign]').forEach(sign);
}
/* Animates a redraw; a tile and the tool it opens share one name, so the tile grows into the tool. */
function paint(from){
  if(still||calm||!document.startViewTransition)return draw();
  /* the ground, the name and the instrument travel from the tile to the screen, each by itself */
  const mark=()=>{$$('[data-vt]').forEach(e=>{e.style.viewTransitionName='';delete e.dataset.vt});
    const e=over.innerHTML?over:from&&$(`.tile[data-go="${from}"]`);if(!e||!from)return;
    for(const [n,p] of [['tool',e],['tool-name',$('.bar .name,.name',e)],['tool-inst',$('.inst,.g',e)],['tool-val',$('.num b,.val',e)]])if(p){p.style.viewTransitionName=n;p.dataset.vt=1}};
  const k=toolOf(from||'');document.documentElement.style.setProperty('--growing',TOOLS[k]?`color-mix(in srgb,var(--fill-${k}) 82%,#000)`:'transparent'); // solid from the first moment
  document.documentElement.classList.toggle('closing',!!over.innerHTML);
  mark(); document.startViewTransition(()=>{draw();mark()}).ready.catch(()=>{}); // a fast second tap may cancel the motion; the screen is still drawn
}
function show(h){const from=over.innerHTML?route:h;if(!over.innerHTML)woke=performance.now();route=h;S.panel=false;dlg.close();paint(from=='level-ok'?'level':from)}
const nav=h=>{history.pushState({app:1},'','#'+h);show(h)};
addEventListener('popstate',e=>{const h=location.hash.slice(1)||'home';if(e.state)return show(h);dlg.close();route=h;history.replaceState({app:1},'');enter(h)});

let heard=tuned();
function live(){
  if(heard!=tuned()){heard=tuned();return draw()} // the note and its word change, not only the numbers
  for(const e of $$('[data-v]')){const t=V[e.dataset.v]();if(e.textContent!=t)e.textContent=t}
  for(const e of $$('[data-g]')){const n=e.dataset.g,f=n.startsWith('raw:')?rawG(n.slice(4)):G[n];if(e.clientWidth&&(over.contains(e)||!over.innerHTML))e.innerHTML=f(e.clientWidth,e.clientHeight)}
  for(const e of $$('[data-level]'))if(e.dataset.w!=String(isLevel())){e.innerHTML=verdict();e.dataset.w=isLevel();e.closest('.answer')?.classList.toggle('good',isLevel())}
}

/* ---------- actions ---------- */
function setLight(on){
  S.on=on; S.left=still&&S.auto==10?582:S.auto*60;
  if(on&&fills()){if(!isLit(route))S.lightFrom=route;return nav(S.mode=='red'?'red-light':'screen-light')}
  if(!on&&isLit(route))return nav(S.lightFrom=='light-on'?'home':S.lightFrom);
  if(!on&&route=='light-on'){route='home';history.replaceState({app:1},'','#home')}
  S.flip=performance.now(); draw();
}
const flash=()=>{S.done=true;draw();setTimeout(()=>{S.done=false;draw()},1400)};
const DO={
  power:()=>setLight(!S.on), panel:()=>{S.panel=!S.panel;draw()},
  back:()=>nav(route=='stage'?'concert':baseRoute()),
  open:x=>{S.open=S.open==x?null:+x;draw();$('.more')?.scrollIntoView({block:'nearest'})}, view:x=>{S.view[route]=+x;draw()},
  auto:x=>{S.auto=+x;S.left=S.auto*60;dlg.close();draw()},
  colour:x=>{S.color=x;S.custom=false;draw()}, colourCustom:()=>{S.custom=true;draw();mix('hue')}, sosReset:()=>{S.sos='SOS';draw()},
  toggle:x=>{S[x]=!S[x];draw()}, copy:()=>{navigator.clipboard?.writeText(`${LAT.toFixed(5)}, ${lon().toFixed(5)}`).catch(()=>{});flash()},
  share:()=>{if(S.saving)return;const again=()=>{SHEETS.about();$('[data-do=share]',dlg).focus()};S.saving=true;S.failed=false;again();
    setTimeout(()=>{S.saving=false;S.failed=Q.has('fail');if(!S.failed)S.share=!S.share;if($('[data-do=share]',dlg)&&dlg.open)again()},600)}, beat:()=>{S.beat=!S.beat;SHEETS.advanced()},
  calMag:()=>{S.magZero=raw('mag',T);S.since.mag=T;flash()},
  calLevel:()=>{S.zp=S.pitch;S.zr=S.roll;flash()}, calCompass:flash, calAlt:()=>{SIG.baro[0]=66;flash()},
  reset:()=>{if(route.startsWith('level'))S.zp=S.zr=0;else{const k={magnetic:'mag',mic:'mic',altitude:'alt',vibration:'vib',acceleration:'kmh'}[route];S.since[k]=T;if(k=='alt')S.since.baro=T;if(k=='kmh')S.since.acc=T}draw()},
  enable:k=>{S[k]=true;if(/-(gate|off)$/.test(route)){route=toolOf(route);history.replaceState({app:1},'','#'+route)}paint()},
  ink:x=>{S.ink=x;S.inkCustom=false;draw()}, inkCustom:()=>{S.inkCustom=true;S.ink=hue(S.inkHue);draw();mix('inkHue')},
  useTpl:x=>{S.text=x;dlg.close();draw()}, fav:x=>{S.fav=S.fav.includes(x)?S.fav.filter(y=>y!=x):[...S.fav,x];SHEETS.templates()}, close:()=>dlg.close(), ...SHEETS
};
addEventListener('click',e=>{
  if(moved&&e.detail){moved=false;return} // the end of a swipe is not a tap
  if(e.target==dlg)return dlg.close();
  const b=e.target.closest('button');if(!b)return;const d=b.dataset;
  if(d.page)return toPage(+d.page);
  if(d.go)return nav(d.go);
  if(d.set){S[d.set]=d.val;
    if(d.set=='mode'&&S.on&&fills())return setLight(true);
    return d.set=='effect'?SHEETS.advanced():d.set=='lang'?SHEETS.policy():draw()}
  DO[d.do]?.(d.val);
});
addEventListener('input',e=>{const t=e.target,k=t.dataset.range;
  if(k){S[k]=+t.value;t.style.setProperty('--p',(t.value-t.min)/(t.max-t.min)*100+'%');
    $$(`[data-r="${k}"]`).forEach(o=>o.textContent=said(k)+({hz:' Hz',bright:' %',sea:' hPa'}[k]||''));
    if(k=='inkHue'){S.ink=hue(S.inkHue);document.body.style.setProperty('--sign',S.ink)}
    $('.mix')?.style.setProperty('--c',hue(+t.value)); $('.lit')?.style.setProperty('--c',litColour());
    $(k=='inkHue'?'[data-do=inkCustom]':'[data-do=colourCustom]')?.style.setProperty('--c',hue(S[k]));
    live();$$('[data-sign]').forEach(sign)}
  if(t.id=='msg'){S.text=t.value;$$('[data-sign]').forEach(sign)}
  if(t.id=='sos'){S.sos=t.value;$('[data-do=sosReset]').hidden=t.value=='SOS'}
});
dlg.addEventListener('close',()=>{if(S.custom||S.inkCustom)draw()}); // a new custom colour reaches every swatch
dlg.addEventListener('cancel',e=>{const b=$('.back-title [data-do]',dlg);if(b){e.preventDefault();b.click()}});
addEventListener('keydown',e=>{const t=e.target.closest?.('[role=radio]');if(!t||!/^Arrow/.test(e.key))return;
  const a=$$('[role=radio]',t.closest('[role=radiogroup]')),n=a[(a.indexOf(t)+(/Right|Down/.test(e.key)?1:-1)+a.length)%a.length];e.preventDefault();n.focus();n.click()});
addEventListener('resize',()=>{toPage(page,false);markPage();draw()});
history.replaceState({app:1},'');
enter(route);
if(!still){const dt=calm?1:.1;setInterval(()=>{T+=dt;if(toolOf(route)=='check')S.tested+=dt;
    const near=S.tested>6?'Far':S.tested>4?'Near':'';if(near!=S.near){S.near=near;draw()} // plays the hand over the screen
    live()},dt*1000);
  setInterval(()=>{if(S.on&&S.auto&&--S.left<=0)setLight(false)},1000)}
