/* The large instrument of each tool. It stands on the colour of the tool, without a box, and shows the real reading.
   Each function gets the size and gives an SVG. Loaded before app.js; the names it uses from there exist once it draws. */
const EDGE=()=>parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--page-edge')); // charts run to the edge of the screen, words do not
const deg=a=>a*Math.PI/180, clamp=(x,a,b)=>Math.max(a,Math.min(b,x));
const polar=(a,r)=>[r*Math.sin(deg(a)),-r*Math.cos(deg(a))]; // 0 is up, clockwise
const arc=(a,b,r)=>{const [x,y]=polar(a,r),[X,Y]=polar(b,r);return`M${x} ${y}A${r} ${r} 0 ${Math.abs(b-a)>180?1:0} ${b>a?1:0} ${X} ${Y}`};
const says=(x,y,s,o='',size=13)=>`<text x="${x}" y="${y}" fill="${C.text}" font-size="${size}" ${o}>${s}</text>`;
const MID='text-anchor="middle" dominant-baseline="central"';
/* 0 to 1 while a tool wakes up: needles rise from zero, a dial turns in */
let woke=-1e9;
const wake=()=>{if(still||calm)return 1;const t=clamp((performance.now()-woke)/900,0,1);return 1-(1-t)**4};

/* A round gauge over 220 degrees. zones: [[from, to, word]], ticks: [[value, words]]. The needle stands at val, the band is filled from zero. */
function gauge(cx,cy,R,{lo,hi,val,zero=lo,ticks=[],zones=[],small=0,good,fill=true,ends}){
  const A=v=>-110+220*(clamp(v,lo,hi)-lo)/(hi-lo),t=Math.max(12,R*.11),r=R-t/2; let b='';
  if(zones.length)zones.forEach(([a,z],i)=>{const f=A(a)+(i?.8:0),l=A(z)-(i<zones.length-1?.8:0),e=Math.min(l,A(val)),u=t*(.55+.45*i/(zones.length-1));b+=`<path d="${arc(f,l,r)}" fill="none" stroke="${C.ghost}" stroke-width="${u}"/>`+(e>f+.3?`<path d="${arc(f,e,r)}" fill="none" stroke="${C.ink}" stroke-width="${u}"/>`:'')});
  else b+=`<path d="${arc(-110,110,r)}" fill="none" stroke="${C.ghost}" stroke-width="${t}"/>`+(!fill||val==null||Math.abs(A(val)-A(zero))<.5?'':`<path d="${arc(Math.min(A(zero),A(val)),Math.max(A(zero),A(val)),r)}" fill="none" stroke="${C.ink}" stroke-width="${t}"/>`);
  if(good)b+=`<path d="${arc(A(good[0]),A(good[1]),r)}" fill="none" stroke="${C.zone}" stroke-width="${t}"/>`;
  if(small)for(let v=lo;v<=hi+1e-6;v+=small){const [x,y]=polar(A(v),R-t-6),[X,Y]=polar(A(v),R-t-12);b+=`<path d="M${x} ${y}L${X} ${Y}" stroke="${C.tick}" stroke-width="1.5"/>`}
  for(const [v,s] of ticks){const [x,y]=polar(A(v),R-t-6),[X,Y]=polar(A(v),R-t-18),[p,q]=polar(A(v),R-t-34);b+=`<path d="M${x} ${y}L${X} ${Y}" stroke="${C.text}" stroke-width="2.5"/>`+says(p,q,s,MID,R>130?16:13)}
  if(ends){const [x,y]=polar(110,R-t/2);b+=says(-x,y+24,ends[0],MID)+says(x,y+24,ends[1],'text-anchor="end" dominant-baseline="central" dx="'+t/2+'"')}
  if(val!=null){const a=A(zero)+(A(val)-A(zero))*wake(),n=R-t-50;b+=`<g transform="rotate(${a})"><path d="M-6 0L-2 ${-n}h4L6 0z" fill="${C.text}"/></g>`}
  return`<g transform="translate(${cx} ${cy})">${b}<circle r="11" fill="${C.text}"/><circle r="4" fill="var(--page)"/></g>`;
}
/* The last minute as a hill along the lower edge of the instrument, over the whole width of the screen */
function strip(w,y,h,k,lo,hi,top){
  const e=EDGE(),Y=q=>y+h-(h-6)*(clamp(q,lo,hi)-lo)/(hi-lo),a=hist(k,120),x=w-e;
  const i=a.findIndex(q=>q!=null),d=pathOf(a,0,x,Y),v=now(k);
  return(top?`<path d="M0 ${Y(hi)}H${w}" stroke="${C.line}"/>`+says(e,Y(hi)-6,top):'')+(i<0?'':`<path d="${d}V${Y(lo)}H${x*i/119}Z" fill="${area}"/><path d="${d}" fill="none" stroke="${C.ink}" stroke-width="2.5" stroke-linejoin="round"/>`)
    +(v==null?'':`<circle cx="${x}" cy="${Y(v)}" r="5" fill="${C.text}"/>`)+says(e,y+h+18,'60 s ago')+says(x,y+h+18,'Now','text-anchor="end"');
}
/* Gauge on top, strip under it. Low screens keep the gauge and make the strip lower. */
function dialAndStrip(w,h,g,s){
  const e=EDGE(),sh=clamp(h*.24,44,120),top=h-sh-22,free=top-(s[3]?26:10)-(g.ends?16:0),R=Math.min(w/2-e,free/1.38,250);
  return svg(w,h,gauge(w/2,(free-R*1.38)/2+R,R,g)+strip(w,top,sh,...s));
}

const BIG={
  /* The rose turns, the mark on top stays. The bright arc is the angle from north to where you look. */
  compass(w,h){
    const R=Math.min(w/2-EDGE()+8,h/2-14,330),hd=now('head')-60*(1-wake()),k=Math.sqrt(R/165),band=42*k,r=R-band;let ring='',rose='',words='';
    for(let a=0;a<360;a+=3){const big=a%30==0;if(!big)ring+=`<path d="M0 ${-R+4}v${a%15?6*k:10*k}" stroke="${C.tick}" stroke-width="1.5" transform="rotate(${a})"/>`}
    for(let a=0;a<360;a+=30){const [x,y]=polar(a-hd,R-band*.62),c={0:'N',90:'E',180:'S',270:'W'}[a];
      words+=`<text x="${x}" y="${y}" ${MID} fill="${a?C.text:'var(--north)'}" font-size="${(c?22:14)*k}" font-weight="${c?700:400}">${c??a}</text>`}
    /* eight points, each one light and one dark side; the long ones reach the ring */
    for(const [step,len,wide,off] of [[90,.56,.115,45],[90,.86,.155,0]])for(let a=off;a<360;a+=step){const n=r*len,s=r*wide,north=!a;
      rose+=`<g transform="rotate(${a})"><path d="M0 ${-n}L${-s} ${-s}L0 0z" fill="${north?'var(--north)':off?C.ghost:'var(--rose)'}"/><path d="M0 ${-n}L${s} ${-s}L0 0z" fill="${north?'var(--north-dark)':off?'var(--dial-line)':'var(--rose-dark)'}"/></g>`}
    const [p,ro]=tilt(),q=r*.2,s=q*.075,flat=Math.hypot(p,ro)<2;
    return svg(w,h,`<g transform="translate(${w/2} ${h/2+10})"><circle r="${R}" fill="${C.well}"/><circle r="${r}" fill="var(--dial)"/>
      <path d="${arc(-((hd%360+360)%360>180?0:hd),(hd%360+360)%360>180?360-hd:0,r)}" fill="none" stroke="var(--north)" stroke-width="4"/>
      <g transform="rotate(${-hd})">${ring}${rose}</g>${words}
      <circle r="${q}" fill="var(--dial)" stroke="${flat?C.good:C.tick}" stroke-width="2"/><circle r="${q*.42}" fill="none" stroke="${C.ghost}" stroke-width="1.5"/><circle cx="${clamp(ro*s*2,-q*.55,q*.55)}" cy="${clamp(-p*s*2,-q*.55,q*.55)}" r="${q*.34}" fill="${flat?C.good:C.text}"/>
      <path d="M0 ${-R-2}l-9 -15h18z" fill="${C.text}"/></g>`)},

  /* A real level: the round glass, and the two tubes beside it, each with its own bubble */
  bubble(w,h){
    const e=EDGE(),tube=clamp(w*.105,36,56),gap=14,R=Math.min((w-2*e-tube-gap)/2,(h-tube-gap)/2,280),W=2*R+gap+tube,x0=(w-W)/2,y0=(h-W)/2,cx=x0+R,cy=y0+R,[p,r]=tilt(),k=isLevel(),good=k?C.good:C.text,f=wake();
    const s=R/12.5*f;let x=r*s,y=-p*s;const l=Math.hypot(x,y),m=R*.84;if(l>m){x*=m/l;y*=m/l}
    let b=`<circle cx="${cx}" cy="${cy}" r="${R}" fill="${C.well}"/><circle cx="${cx}" cy="${cy}" r="${R*.8}" fill="var(--dial)"/><circle cx="${cx}" cy="${cy}" r="${R*.4}" fill="${C.well}"/>`;
    b+=`<path d="M${cx-R*.8} ${cy}H${cx-R*.18}M${cx+R*.18} ${cy}H${cx+R*.8}M${cx} ${cy-R*.8}V${cy-R*.18}M${cx} ${cy+R*.18}V${cy+R*.8}" stroke="${C.ghost}" stroke-width="1.5"/>`
      +says(cx+8,cy+R*.4-8,'5°')+says(cx+8,cy+R*.8-8,'10°')
      +`<g class="glass"><circle cx="${cx+x}" cy="${cy+y}" r="${R*.145}" fill="${good}"/><path d="${arc(-70,10,R*.095)}" transform="translate(${cx+x} ${cy+y})" fill="none" stroke="${C.well}" stroke-width="3" stroke-linecap="round" opacity=".55"/></g>
      <circle cx="${cx}" cy="${cy}" r="${R*.18}" fill="none" stroke="${good}" stroke-width="${k?4:2}"/>`;
    const vial=(X,Y,L,T,q,up)=>{const c=L/2,o=clamp(q*L/25*f,-c+T,c-T),ok=Math.abs(q)<.5,z=T*.62;
      return`<g transform="translate(${X} ${Y})${up?' rotate(90)':''}"><rect x="0" y="${up?-T:0}" width="${L}" height="${T}" rx="${T/2}" fill="${C.well}"/><g transform="translate(0 ${up?-T:0})"><rect x="${c+o-T*.8}" y="${(T-z)/2}" width="${T*1.6}" height="${z}" rx="${z/2}" fill="${ok?C.good:C.text}"/><path d="M${c-T*.95} 5V${T-5}M${c+T*.95} 5V${T-5}" stroke="${ok?C.good:C.tick}" stroke-width="2"/></g></g>`};
    return svg(w,h,b+vial(x0,y0+2*R+gap,2*R,tube,r)+vial(x0+2*R+gap,y0,2*R,tube,-p,true))},

  magnetic(w,h){const m=2500/S.sens,q=[0,.1,.35,.6,.85,1].map(x=>x*m);
    return dialAndStrip(w,h,{lo:0,hi:m,val:now('mag'),zones:q.slice(0,5).map((a,i)=>[a,q[i+1]]),small:m/25,ticks:[0,1,2,3,4,5].map(i=>[m*i/5,Math.round(m*i/5)])},['mag',0,Math.ceil(Math.max(m*.4,...seen('mag'))/10)*10,Math.ceil(Math.max(m*.4,...seen('mag'))/10)*10+' µT'])},

  /* The level of the last seconds, mirrored, as a voice looks in a recorder */
  micro(w,h){const e=EDGE(),bot=h-26,cy=bot/2,x0=e+44,n=Math.floor((w-e-x0)/7),a=hist('mic',n),A=q=>(bot/2-4)*clamp((q+60)/60,0,1)*wake();let b='';
    for(const [q,l] of [[0,'0 dBFS'],[-20,'−20'],[-40,'−40']]){const y=A(q);b+=`<path d="M${x0} ${cy-y}H${w}" stroke="${C.line}"/>`}
    a.forEach((q,i)=>{if(q==null)return;const H=Math.max(2,A(q)),x=x0+(i+.5)*7,last=i==n-1;b+=`<rect x="${x-(last?3:2)}" y="${cy-H}" width="${last?6:4}" height="${2*H}" rx="${last?3:2}" fill="${last?C.text:C.ink}" opacity="${last?1:.35+.6*i/n}"/>`});
    b+=says(e,cy-A(0)+10,'0')+says(e,cy-A(-20)+5,'−20')+says(e,cy-A(-40)+5,'−40')+says(e,cy+5,'dBFS');
    return svg(w,h,b+says(x0,h-4,'60 s ago')+says(w-e,h-4,'Now','text-anchor="end"'))},

  /* Both heights as two ridges of hills. They end at the tape, where your height is the mark. */
  altitude(w,h){const e=EDGE(),x=w-e-84,m=h*.46,per=clamp(h/22,11,24),y=q=>m-(q-now('alt'))*per;let b='';
    const hill=(k,c,f,name,dy)=>{const a=hist(k,120),i=a.findIndex(q=>q!=null);if(i<0)return'';const d=pathOf(a,0,x,y);return`<path d="${d}V${h}H${x*i/119}Z" fill="${f}"/><path d="${d}" fill="none" stroke="${c}" stroke-width="2.5" stroke-linejoin="round"/>`+says(e,y(a[Math.min(119,i+20)])+dy,name)};
    b+=hill('baro',C.tick,'color-mix(in srgb,var(--ink) 9%,transparent)','Barometer',-14)+hill('alt',C.ink,'color-mix(in srgb,var(--ink) 11%,transparent)','GPS',30);
    const X=x+14;for(let u=Math.floor(now('alt')-m/per);u<=now('alt')+(h-m)/per+1;u++){const Y=y(u);if(Y<8||Y>h-8)continue;const big=u%5==0;b+=`<path d="M${X} ${Y}h${big?22:12}" stroke="${big?C.text:C.tick}" stroke-width="${big?2.5:1.5}"/>`+(big&&Math.abs(Y-m)>16?says(X+30,Y,u,'dominant-baseline="central"',16):'')}
    b+=`<path d="M${x} ${m}l14 -9v18z" fill="${C.text}"/><path d="M${X} ${m}h${w-X}" stroke="${C.text}" stroke-width="3"/>`;
    return svg(w,h,b+says(e,h-10,'60 s ago')+says(x-6,h-10,'Now','text-anchor="end"'))},

  /* One ring for three seconds, the newest in the middle, like the rings of a tree. Its width is the strongest shake of that time. */
  vibration(w,h){
    if(S.view.vibration==1)return svg(w,h,strip(w,16,h-40,'vib',0,4)+[1,2,3].map(q=>`<path d="M0 ${16+h-40-(h-46)*q/4}H${w}" stroke="${C.line}"/>`+says(EDGE(),16+h-40-(h-46)*q/4-5,q+(q==3?' m/s²':''))).join(''));
    if(S.view.vibration==2)return`<div style="position:absolute;inset:0 var(--page-edge)">${freq(w-2*EDGE(),h)}</div>`;
    const N=10,R=Math.min(w/2-EDGE()+8,h/2-14,300),r0=R*.24,s=(R-r0)/(N+.5),f=(T/3)%1;let b='';
    for(let i=0;i<N;i++){const from=(Math.floor(T/3)-i)*3,r=r0+(i+f*(still?0:1)+.5)*s;if(from<since('vib')||r>R-s/2)continue;
      const v=Math.max(...[0,.5,1,1.5,2,2.5].map(q=>at('vib',from-q)));b+=`<circle r="${r}" fill="none" stroke="${C.ink}" stroke-width="${(1.5+(s-3)*clamp((v-.4)/2.6,0,1)**1.6)*wake()}"/>`}
    const v=now('vib'),d=still?0:Math.sin(T*60)*Math.min(v,4)*1.6,u=r0*.5;
    return svg(w,h,`<g transform="translate(${w/2} ${h/2-12})">${b}<circle r="${r0-4}" fill="${C.text}"/><g transform="translate(${d} 0) rotate(${d*1.5})"><rect x="${-u*.58}" y="${-u}" width="${u*1.16}" height="${u*2}" rx="${u*.22}" fill="var(--page)"/><rect x="${-u*.4}" y="${-u*.72}" width="${u*.8}" height="${u*1.3}" fill="${C.text}"/></g></g>`
      +says(w/2,h-4,'One ring is 3 seconds. Thick is strong.','text-anchor="middle"'))},

  acceleration(w,h){return S.view.acceleration
    ?dialAndStrip(w,h,{lo:0,hi:120,val:now('kmh'),small:10,ticks:[0,20,40,60,80,100,120].map(v=>[v,v])},['kmh',0,60,'60 km/h'])
    :dialAndStrip(w,h,{lo:-4,hi:4,zero:0,val:raw('acc',T),small:.5,ticks:[-4,-2,0,2,4].map(v=>[v,v<0?'−'+-v:v]),ends:['Braking','Speeding up']},['acc',0,.4,'0.4 m/s²'])},

  /* You are in the middle, north is up. The disc is as wide as the fix is sure. */
  location(w,h){const R=Math.min(w/2-EDGE()+8,h/2-2,330),m=now('fix'),far=[10,20,50,100,200,500,1000].find(s=>s>m*1.2),a=R*m/far*wake(),p=still?0:(T/2.4)%1;let t='';
    for(let i=0;i<360;i+=5)if(i%90)t+=`<path d="M0 ${-R+4}v${i%30?6:12}" stroke="${C.tick}" stroke-width="1.5" transform="rotate(${i})"/>`;
    for(const [s,i] of [['N',0],['E',90],['S',180],['W',270]]){const [x,y]=polar(i,R-20);t+=`<text x="${x}" y="${y}" ${MID} font-size="22" font-weight="700" fill="${C.text}">${s}</text>`}
    return svg(w,h,`<g transform="translate(${w/2} ${h/2})"><circle r="${R}" fill="${C.well}"/>${t}<circle r="${a}" fill="color-mix(in srgb,var(--fill) 88%,#fff)" stroke="${C.ink}" stroke-width="2.5"/>${still?'':`<circle r="${a*p}" fill="none" stroke="${C.ink}" stroke-width="2" opacity="${1-p}"/>`}${arrow(now('head'),1.5)}
      ${a>70?`<text y="${a-14}" text-anchor="middle" font-size="16" fill="${C.text}">${V.fix()}</text>`:''}${(([x,y])=>says(x,y,far+' m',MID))(polar(135,R-36))}</g>`)},

  /* The needle, and under it the last 10 seconds of the same needle: high is too high */
  tuner(w,h){const e=EDGE(),sh=clamp(h*.32,48,170),top=h-sh-22,R=Math.min(w/2-e,(top-10)/1.38,250),q=cents(T),x=w-e,y=c=>top+sh/2-(sh/2-4)*clamp(c,-50,50)/50;let d='',pen=0;
    for(let i=0;i<=100;i++){const v=cents(T-10+i/10);if(v==null){pen=0;continue}d+=(pen?'L':'M')+(x*i/100).toFixed(1)+' '+y(v).toFixed(1);pen=1}
    return svg(w,h,gauge(w/2,(top-10-R*1.38)/2+R,R,{lo:-50,hi:50,val:q,small:5,good:[-5,5],fill:false,ticks:[-50,-25,0,25,50].map(v=>[v,v<0?'−'+-v:v?'+'+v:0])})
      +`<rect y="${y(5)}" width="${w}" height="${y(-5)-y(5)}" fill="${C.zone}"/><path d="${d}" fill="none" stroke="${C.text}" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round"/>${q==null?'':`<circle cx="${x}" cy="${y(q)}" r="5" fill="${C.text}"/>`}`
      +says(e,top+12,'Too high',halo)+says(e,top+sh-6,'Too low',halo)+says(x,top+sh+20,'Now','text-anchor="end"')+says(e,top+sh+20,'10 s ago'))}
};

/* ---------- the lamp: our own animated icons for the five light modes ---------- */
/* on: the switch slides up, the glass lights, three rays shoot out. The disc fills from the glass. */
const LAMP={
  normal:`<g class="rays"><path d="M32 11V2"/><path d="M17 12L11 4"/><path d="M47 12L53 4"/></g><rect class="glass" x="12" y="17" width="40" height="7" rx="2.5"/><path class="body" d="M13 28h38c0 8-8 9-8 17v14a4 4 0 0 1-4 4H25a4 4 0 0 1-4-4V45c0-8-8-9-8-17z"/><rect class="track" x="28.5" y="41" width="7" height="16" rx="3.5"/><circle class="knob" cx="32" cy="53.5" r="3.5"/>`,
  strobe:`<g class="rays"><path d="M9 20L2 15"/><path d="M7 33H-2"/><path d="M9 46l-7 5"/><path d="M55 20l7-5"/><path d="M57 33h9"/><path d="M55 46l7 5"/></g><path class="bolt" d="M37 3L14 36h14l-4 25 25-35H34z"/>`,
  sos:`<g class="morse">${[8,20,32].map(x=>`<circle cx="${x+12}" cy="10" r="4"/>`).join('')}${[6,24,42].map(x=>`<rect x="${x}" y="28" width="16" height="8" rx="4"/>`).join('')}${[8,20,32].map(x=>`<circle cx="${x+12}" cy="54" r="4"/>`).join('')}</g>`,
  red:`<path class="moon" d="M40 6a27 27 0 1 0 18 40A24 24 0 0 1 40 6z"/><g class="stars"><circle cx="50" cy="14" r="2.5"/><circle cx="58" cy="26" r="2"/><circle cx="46" cy="28" r="1.5"/></g>`,
  screen:`<path fill-rule="evenodd" d="M20 3h24a5 5 0 0 1 5 5v48a5 5 0 0 1-5 5H20a5 5 0 0 1-5-5V8a5 5 0 0 1 5-5zM20 11v40h24V11z"/><rect class="face" x="20" y="11" width="24" height="40"/>`
};
const lampIcon=(mode,on,c='')=>`<svg class="li li-${mode} ${on?'on':''} ${c}" viewBox="0 0 64 64" aria-hidden="true">${LAMP[mode]}</svg>`;
