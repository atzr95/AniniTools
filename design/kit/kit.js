/* AniniTools kit page. It runs after the drawing's own app.js and draws every approved part with that code,
   so the kit cannot drift from the drawing. What the drawing leaves out is under NEW PARTS.
   Add ?still to the address to stop all live values (for pictures). */

/* ---------- the drawing in its phone form, on every window width ---------- */
for(const sheet of document.styleSheets){
  if(!sheet.href.includes('/app/'))continue;
  for(const r of [...sheet.cssRules]){
    if(r.media&&/width/.test(r.conditionText)){ // only dialogs keep their tablet rules: they open over this page
      for(let i=r.cssRules.length;i--;)if(!(/min-width/.test(r.conditionText)&&r.cssRules[i].selectorText?.startsWith('dialog')))r.deleteRule(i);
      continue}
    // states and ids as classes, copied from the same rule
    const t=r.cssText,c=t.replaceAll(':active','.is-pressed').replaceAll(':focus-visible','.is-focus').replaceAll('#switch','.pageswitch').replaceAll('body.night','.night');
    if(r.selectorText&&c!=t)sheet.insertRule(c,sheet.cssRules.length);
  }
}
const css=n=>getComputedStyle(document.documentElement).getPropertyValue('--'+n).trim();
const DRAWING='../app/index.html';
Object.assign(IC,{warn:0xe6cb,sync:0xe62f});
Object.assign(S,{strength:48,value:100,inkHue:330,inkStrength:48,inkValue:100,warned:false,page:0});
V.total=()=>n1(now('field'));

/* ---------- a part: the drawing's code with its own small state ---------- */
const parts=[];
/* Runs f as if the app were in state st. st.sig changes a sensor signal. */
const using=(st,f)=>{const old={...S},sig={...SIG};Object.assign(S,st);Object.assign(SIG,st.sig);try{return f()}finally{Object.assign(S,old);Object.assign(SIG,sig)}};
/* An own colour is the hue of the drawing, its strength (0 is white, 100 is pure) and its brightness (0 is black). */
const tint=(h,s=100,v=100)=>{const f=n=>{const k=(n+h/60)%6;return Math.round(2.55*v*(1-s/100*Math.max(0,Math.min(k,4-k,1))))};return`rgb(${f(5)} ${f(3)} ${f(1)})`};
const OWN={false:['hue','strength','value'],true:['inkHue','inkStrength','inkValue']}, mine=ink=>tint(...OWN[ink].map(k=>S[k])); // Screen light, or the sign of Concert mode
const own=h=>h.replaceAll(hue(S.hue),mine(false)).replaceAll(hue(S.inkHue),mine(true));
function html(i){const {st,render}=parts[i];
  return using(st,()=>own(render())).replace(/data-(v|g)="([^"]+)"/g,(m,t,k)=>{const id=`@${i} ${k}`; // each live value and picture reads the state of its own part
    if(t=='v')V[id]??=()=>using(st,V[k]);else G[id]??=(w,h)=>using(st,()=>(k.startsWith('raw:')?rawG(k.slice(4)):G[k])(w,h));
    return`data-${t}="${id}"`}).replaceAll(' data-level','')}
const part=(st,render)=>`<div class="part" data-part="${parts.push({st,render})-1}"></div>`;
const box=i=>$(`[data-part="${i}"]`);
function refresh(el){$$('[data-v]',el).forEach(e=>e.textContent=V[e.dataset.v]());$$('[data-g]',el).forEach(e=>e.innerHTML=G[e.dataset.g](e.clientWidth,e.clientHeight))}
/* Draws again and keeps the focus on the same control */
function keepFocus(el,f){const all=()=>$$('button,input',el),n=all().indexOf(document.activeElement);f();if(n>=0)all()[n]?.focus({preventScroll:true})}
function repaint(i){const el=box(i),{st}=parts[i];keepFocus(el,()=>{el.style.setProperty('--sign',using(st,()=>S.ink));el.innerHTML=html(i);refresh(el);signs(el)})}
const signs=el=>$$('[data-sign]',el).forEach(c=>using(parts[c.closest('.part').dataset.part].st,()=>sign(c)));
/* The part lends its state to S for one change, or for as long as a dialog is open. */
let loan=null;
function lend(i){const old={...S};Object.assign(S,parts[i].st);loan={i,old,before:{...S}}}
function giveBack(){const {i,old,before}=loan;loan=null;for(const k in S)if(S[k]!==before[k])parts[i].st[k]=S[k];Object.assign(S,old);repaint(i)}
const change=(i,f)=>{lend(i);f();giveBack()};
/* one piece of a drawing's screen */
const pick=(h,sel)=>{const t=document.createElement('template');t.innerHTML=h;return $$(sel,t.content).map(e=>e.outerHTML).join('')};
const inTool=(k,sel)=>`<div class="tool c-${k}">${pick(tool(k,TOOLS[k]()),sel)}</div>`;

/* ================= NEW PARTS ================= */

/* Not available: the button keeps its place, its reason stands above it. Never a dead button without a word. */
const off=(label,why)=>`<div class="why" style="justify-content:flex-end;margin:0">${why}</div><div class="acts" style="margin-top:var(--space-tight)">${RESET}<button class="act" aria-disabled="true" aria-label="${label}, not available. ${why}">${label}</button></div>`;

/* No value yet. The name stays, the value row says so, the instrument shows its empty scale. */
const WAIT=`<span class="offmark">${ic('sync','s')}Updating</span>`;

/* The SOS text opens like Auto-off, because a field in this row would stand under the keyboard. */
const sosRow=()=>`<button class="auto" data-do="sos"><span>Message</span><span>${esc(S.sos)}</span>${ic('more','s')}</button>`;
const slotOf=()=>S.mode=='sos'?sosRow():slot();

/* The phone has no such sensor, or it gives nothing. Same skeleton as the permission gate, without an action that cannot help. */
const NONE={magnetic:'magnetic sensor',vibration:'motion sensor',level:'motion sensor',compass:'magnetic sensor',altitude:'pressure sensor'};
const missing=(k,wait)=>`<div class="tool gate c-${k}">${bar(k)}<div class="answer"><h2>${wait?'Waiting for a reading':'Not on this device'}</h2></div><div class="inst"${wait?'':' style="color:var(--color-control)"'}>${ic(k,'xl')}</div><p>${wait?`The ${NONE[k]} has not answered yet.`:`This phone has no ${NONE[k]}.`}</p></div>`;

/* A question. Focus starts on Cancel. Outside tap, Escape and Back mean Cancel. */
const ask=({icon,title,text,yes,run,body=''})=>{dlg.className='';dlg.innerHTML=`<h2 class="name">${icon}<span>${title}</span></h2>${text?`<p>${text}</p>`:''}${body}
  <div class="acts">${act('Cancel','close')}<button class="act main" data-do="${run}">${yes}</button></div>`;if(!dlg.open)dlg.showModal()};
const SOSMAX=20, sosWhy=t=>!t.trim()?'Type a message':/[^A-Z0-9 ]/i.test(t)?'Only A to Z, 0 to 9 and spaces':'';
const sosCheck=()=>{const t=$('input',dlg).value,why=sosWhy(t),save=$('.act.main,[aria-disabled]',dlg);
  $('.why',dlg).innerHTML=why&&(t.trim()?ic('error'):'')+why;$('.why',dlg).classList.toggle('bad',!!why&&!!t.trim());$('.field',dlg).classList.toggle('bad',!!why&&!!t.trim());
  $('.count',dlg).textContent=`${t.length} of ${SOSMAX}`;$('.link',dlg).hidden=t.toUpperCase()=='SOS';
  save.classList.toggle('main',!why);why?save.setAttribute('aria-disabled','true'):save.removeAttribute('aria-disabled')};
/* The one colour picker: three sliders. The quick colours are on the screen it opens from. It works at once. */
const hsvOf=c=>{const [r,g,b]=[1,3,5].map(i=>parseInt(c.slice(i,i+2),16)/255),v=Math.max(r,g,b),d=v-Math.min(r,g,b),h=!d?0:v==r?(g-b)/d+6:v==g?(b-r)/d+2:(r-g)/d+4;return[h%6*60,v&&d/v*100,v*100].map(Math.round)};
const isMine=(ink,c)=>String(hsvOf(c))==String(OWN[ink].map(k=>S[k]));
const mixLook=ink=>{const [h,s]=OWN[ink].map(k=>S[k]);return`--c:${mine(ink)};--pure:${tint(h)};--full:${tint(h,s)}`};
const picker=ink=>()=>{const [h,s,b]=OWN[ink];dlg.className='';dlg.innerHTML=`<h2>Custom colour</h2>
  <div class="mix" data-ink="${ink}" style="${mixLook(ink)}"><span></span>${range(h,0,360,1,'Colour','hue')}${range(s,0,100,1,'Strength','strength')}${range(b,0,100,1,'Brightness','value')}</div>${act('Done','close')}`;if(!dlg.open)dlg.showModal()};
/* After a change: the dot, the tracks, the knobs and the chosen preset */
function mixed(){const m=$('.mix',dlg),ink=m.dataset.ink=='true';if(ink)S.ink=mine(true);m.style.cssText=mixLook(ink);
  $$('input',m).forEach(t=>{t.value=S[t.dataset.range];t.style.setProperty('--p',(t.value-t.min)/(t.max-t.min)*100+'%')});$$('.sw',dlg).forEach(b=>b.ariaChecked=isMine(ink,b.dataset.val))}

/* Every dialog and sheet of the app by name. The ones from the drawing come from SHEETS. */
const LAYER={...SHEETS,
  colour:picker(false), ink:picker(true),
  strobe:()=>ask({icon:ic('warn','warn'),title:'Flashing light',text:'Fast flashes can cause seizures in some people. Keep the light away from eyes.',yes:'Start',run:'strobeStart'}),
  unsaved:()=>ask({icon:ic('error','err'),title:'Could not save changes',text:'Your last changes are lost when you leave Concert mode.',yes:'Try again',run:'saved'}),
  sos:()=>{ask({icon:'',title:'SOS message',yes:'Save',run:'sosSave',body:`<div class="field"><input type="text" aria-label="Message" aria-describedby="sos-why" maxlength="${SOSMAX}" autocapitalize="characters" autocomplete="off" spellcheck="false" value="${esc(S.sos)}"><button class="link" data-do="sosClear" aria-label="Reset message to SOS">Reset</button></div>
    <div class="under"><span class="why" id="sos-why" role="status"></span><span class="label count"></span></div>`});sosCheck()}
};
/* Opens one layer. i: the part whose state it changes. tool: gives it the tool's colour. */
function openLayer(name,{i,tool='home'}={}){
  if(i!=null&&!dlg.open)lend(i);
  const r=route;route=tool;LAYER[name]();route=r;dlg.dataset.layer=name;
  dlg.classList.toggle('bright',['advanced','ink'].includes(name)); // the sign behind these options shows each change
  dlg.setAttribute('role',['strobe','unsaved'].includes(name)?'alertdialog':'dialog');dlg.setAttribute('aria-label',$('h2',dlg).textContent.replace(/\p{Co}/gu,'')); // without the icon letter
  (name=='sos'?$('input',dlg):name=='autoOff'?$('[aria-checked=true]',dlg):null)?.focus();
}
dlg.addEventListener('close',()=>{if(loan)giveBack();$$('.part').forEach(signs)});
addEventListener('resize',()=>$$('.part').forEach(signs)); // the drawing has just drawn every sign with its own state
/* The drawing closes a sheet when its empty edge is tapped; only a tap outside may do that. */
dlg.addEventListener('click',e=>{const r=dlg.getBoundingClientRect();if(e.target==dlg&&e.detail&&e.clientX>r.left&&e.clientX<r.right&&e.clientY>r.top&&e.clientY<r.bottom)e.stopPropagation()});
dlg.addEventListener('keydown',e=>{if(e.key=='Enter'&&e.target.matches('.field input')){e.preventDefault();DO.sosSave()}}); // else the same key presses the button that gets the focus back
Object.assign(DO,{
  strobeStart:()=>{S.on=S.warned=true;S.left=S.auto*60;dlg.close()}, saved:()=>{dlg.close();say('done','Changes saved')},
  sosClear:()=>{const f=$('input',dlg);f.value='SOS';sosCheck();f.focus()},
  sosSave:()=>{const f=$('input',dlg);if(sosWhy(f.value))return f.focus();S.sos=f.value.trim().toUpperCase();dlg.close()},
  preset:c=>{hsvOf(c).forEach((v,n)=>S[OWN[$('.mix',dlg).dataset.ink][n]]=v);mixed()},
  shared:()=>openLayer('shared'), policy:()=>openLayer('policy'), about:()=>{const from=dlg.dataset.layer;openLayer('about');$(`[data-do=${from}]`,dlg)?.focus()} // back on the row that opened the text
});

/* A message: what happened, in one or two lines. It has no button; a tap closes it. */
const MSG={done:['ok','good'],note:['off',''],error:['error','bad']};
const msg=(kind,text)=>`<div class="msg" ${kind=='error'?'role="alert"':''}>${ic(MSG[kind][0],MSG[kind][1])}<span>${text}</span></div>`;
let sayTimer;
function say(kind,text,stay=kind=='error'?6000:4000){clearTimeout(sayTimer);const s=$('#say');s.innerHTML=msg(kind,text);
  s.firstChild.animate(less()?[{opacity:0},{opacity:1}]:[{opacity:0,transform:'translateY(16px)'},{opacity:1,transform:'none'}],{duration:less()?ms('fade'):ms('time'),easing:EASE});sayTimer=setTimeout(hush,stay)}
const hush=()=>{const m=$('#say .msg');clearTimeout(sayTimer);if(m)m.animate([{opacity:1},{opacity:0}],{duration:less()?ms('fade'):ms('small'),fill:'forwards'}).finished.then(()=>m.remove())};

/* ================= MOTION ================= */
const ms=n=>parseFloat(css('motion-'+n))*1000, EASE=css('motion-curve');
const less=()=>document.documentElement.classList.contains('less');
document.documentElement.classList.toggle('less',calm);
/* Calls f with 0 to 1 on every frame, along a curve */
const tween=(duration,f,easing=EASE)=>new Promise(ok=>{const a=document.body.animate([],{duration,easing}),step=()=>{const p=a.effect.getComputedTiming().progress;f(p??1);p==null?ok():requestAnimationFrame(step)};step()});
const wait=t=>new Promise(ok=>setTimeout(ok,t));
/* light on and off: ground, ring and words change together */
function lampMove(i,f){const look=()=>{const c=getComputedStyle($('.disc',box(i)));return{backgroundColor:c.backgroundColor,borderColor:c.borderColor,color:c.color}},a=look();f();
  $('.disc',box(i)).animate([a,look()],{duration:less()?ms('fade'):ms('time'),easing:EASE})}
/* the raised ground slides to the chosen word */
function pillMove(i,f){const on=()=>$('.choice [aria-checked=true]',box(i)),a=on()?.getBoundingClientRect();f();const b=on();if(!a||!b||still)return;
  if(less())return b.animate([{backgroundColor:'transparent'},{}],{duration:ms('fade')});
  const s=document.createElement('span'),r=b.getBoundingClientRect(),o=b.offsetParent.getBoundingClientRect();s.className='pill';
  s.style.cssText=`left:${r.x-o.x}px;top:${r.y-o.y}px;width:${r.width}px;height:${r.height}px`;b.style.background='none';b.closest('.choice').append(s);
  s.animate([{transform:`translate(${a.x-r.x}px,${a.y-r.y}px)`,width:a.width+'px'},{}],{duration:ms('small'),easing:EASE}).finished.then(()=>{s.remove();b.style.background=''})}
/* a row opens under itself; the chart is drawn once at full height and uncovered */
async function rowMove(i,f){const more=()=>$('.more',box(i)),
  go=(e,shut,rest,open)=>e.animate(open?[shut,rest]:[rest,shut],{duration:ms(less()?'fade':open?'time':'small'),easing:EASE}),
  move=open=>{const m=more();m.firstElementChild.style.height=m.firstElementChild.clientHeight+'px';
    if(!less())go($('[aria-expanded]>i:last-child',box(i)),{transform:'rotate(0deg)'},{transform:'rotate(180deg)'},open);
    return less()?go(m,{opacity:0},{opacity:1},open):go(m,{height:0,paddingBottom:0,overflow:'hidden'},{overflow:'hidden'},open)};
  if(more())await move(false).finished;f();if(more())move(true)}

/* ---------- taps inside a part ---------- */
document.addEventListener('click',e=>{
  if(e.target.closest('#say'))return hush();
  const el=e.target.closest('.part');if(!el)return;e.stopPropagation();
  const i=+el.dataset.part,p=parts[i],b=e.target.closest('button');
  if(e.target.matches('.lit')&&p.st.panel)return change(i,()=>S.panel=false); // outside tap closes the options
  if(!b||b.ariaDisabled=='true')return;
  const d=b.dataset,x=d.val,go=f=>change(i,f),t=el.querySelector('.tool')?.className.match(/c-(\w+)/)?.[1]||'home';
  if(d.go)return open(`${DRAWING}#${d.go}`,'drawing');
  if(d.page)return go(()=>S.page=+d.page);
  if(d.set)return pillMove(i,()=>go(()=>S[d.set]=x));
  if(d.do=='power'){if(p.st.mode=='strobe'&&!p.st.on&&!p.st.warned)return openLayer('strobe',{i});return $('.disc',el)?lampMove(i,()=>go(()=>{S.on=!S.on;S.left=S.auto*60})):go(()=>S.on=!S.on)}
  if(d.do=='view')return pillMove(i,()=>go(()=>S.view={...S.view,[t]:+x}));
  if(d.do=='open')return rowMove(i,()=>go(()=>S.open=S.open==x?null:+x));
  if(d.do=='panel'){go(()=>S.panel=!S.panel);return $(p.st.panel?'.close':'.tune',el).focus()}
  if(/^(cal|copy)/.test(d.do)){go(()=>S.done=true);return setTimeout(()=>go(()=>S.done=false),1400)}
  if(LAYER[d.do])return openLayer(d.do,{i,tool:t});
  const run={toggle:()=>S[x]=!S[x],beat:()=>S.beat=!S.beat,colour:()=>{S.color=x;S.custom=false},ink:()=>{S.ink=x;S.inkCustom=false},enable:()=>S[x]=true,
    colourCustom:()=>S.custom=true,inkCustom:()=>{S.inkCustom=true;S.ink=mine(true)}}[d.do];
  if(run)go(run);
  if(d.do=='colourCustom')openLayer('colour',{i});
  if(d.do=='inkCustom')openLayer('ink',{i});
});
document.addEventListener('keydown',e=>{const el=e.key=='Escape'&&e.target.closest?.('.part');if(el&&parts[el.dataset.part].st.panel){change(+el.dataset.part,()=>S.panel=false);$('.tune',el).focus()}});
document.addEventListener('input',e=>{const t=e.target,k=t.dataset.range,el=t.closest('.part');
  if(t.closest('.field'))return sosCheck();
  if(!el&&!t.closest('.mix'))return; // the drawing's own code runs its sheets
  e.stopPropagation();const st=el?parts[el.dataset.part].st:S;
  if(!k){st.text=t.value;return signs(el)}
  st[k]=+t.value;t.style.setProperty('--p',(t.value-t.min)/(t.max-t.min)*100+'%');
  if(el){$$(`[data-r="${k}"]`,el).forEach(o=>o.textContent=o.textContent.replace(/^[\d.]+/,t.value));return $('.lit',el)?.style.setProperty('--c',using(st,()=>litColour()))}
  const [h,s,b]=OWN[t.closest('.mix').dataset.ink];
  if(k==h){if(S[s]<5)S[s]=48;if(S[b]<5)S[b]=100} // white and black show no hue, so give them some
  mixed();
});

/* ================= THE PAGE ================= */
const add=(sec,h)=>$('#s-'+sec).insertAdjacentHTML('beforeend',h);
const fig=(label,content,w=342)=>`<figure class="fig ${w==390?'wide':''}" style="--w:${w}px"><figcaption>${label}</figcaption>${content}</figure>`;
const block=(sec,id,title,spec,h)=>add(sec,`<section class="block" id="${id}"><h3>${title}</h3><p class="spec">${spec}</p>${h}</section>`);
const shelf=(...f)=>`<div class="shelf">${f.join('')}</div>`;
const state=(h,cls,sel='button')=>{const t=document.createElement('template');t.innerHTML=h;t.content.querySelector(sel).classList.add(cls);return t.innerHTML};
const frame=(route,title,cls='',live)=>`<div class="phone ${cls}"><iframe title="${title}" src="${DRAWING}${live?'':'?still'}${route=='home'?'':'#'+route}"></iframe></div>`;

/* ---------- colour ---------- */
const probe=document.createElement('span'), pen=document.createElement('canvas').getContext('2d',{willReadFrequently:true});probe.hidden=true;document.body.append(probe);
const rgb=c=>{probe.style.color=c;pen.clearRect(0,0,1,1);pen.fillStyle=getComputedStyle(probe).color;pen.fillRect(0,0,1,1);return[...pen.getImageData(0,0,1,1).data].slice(0,3)};
const hex=c=>'#'+rgb(c).map(v=>v.toString(16).padStart(2,0)).join('');
const lum=c=>{const [r,g,b]=rgb(c).map(v=>v/255).map(v=>v<=.04045?v/12.92:((v+.055)/1.055)**2.4);return .2126*r+.7152*g+.0722*b};
const ratio=(a,b)=>{const [x,y]=[lum(a),lum(b)].sort((p,q)=>q-p);return((x+.05)/(y+.05)).toFixed(1)};
const swatch=(token,name,use,on)=>{const c=`var(--${token})`;return`<div class="swatch" style="--c:${c}"><span></span><span>${name}<small>${use}</small></span><span>${hex(c)}<small>${on?ratio(c,`var(--${on})`)+' to 1':''}</small></span></div>`};
const group=(title,use,list)=>`<section class="block"><h3>${title}</h3><p class="spec">${use}</p><div class="swatches">${list.map(a=>swatch(...a)).join('')}</div></section>`;
add('colour',group('Surfaces','Dark grey in three steps, never near black. No box inside a box.',[
  ['color-background','Background','Every screen'],['color-surface','Surface','Sheets, quiet buttons, bars'],['color-raised','Raised','Pressed, or the chosen one'],['color-raised-pressed','Raised, pressed','A button in a sheet under the finger'],
  ['color-line','Line','Between rows'],['color-control','Control','Tracks, outlines, chevrons','color-background'],['color-stage','Stage','Concert mode only']])
 +group('Text','The number is the contrast on the background, or on the colour named.',[['color-text','Text','Names and values','color-background'],['color-text-muted','Quiet text','Labels, units, second lines','color-background'],['color-on-active','On a filled button','Here on the light yellow','color-light'],['color-on-fill','On a tile','Here on the Magnetic field fill','fill-magnetic']])
 +group('Meaning','Good and bad always come with an icon and a word.',[['color-light','Light','The light, its options and the strobe warning','color-background'],['color-light-off','Light, off','Ground of the light button'],['color-good','Good','Level, done','color-background'],['color-good-on-fill','Good on a tile','Here on the Spirit level fill','fill-level'],['color-good-zone','In tune','The middle of the Tuner scale, under a white needle','color-on-fill'],['color-bad','Bad','Low battery, errors','color-background'],['color-red-light','Red light','The light itself'],['color-red-text','Red text','Every control while the red light is on','color-background']])
 +`<section class="block"><h3>Tools</h3><p class="spec">The bright colour draws icons, words, lines and controls on dark. The fill is the tile, with white on it. The number is the contrast. Text needs 4.5.</p>
  <div class="toolrow head"><span></span><span>On dark</span><span>Fill</span></div>${Object.keys(NAME).map(k=>`<div class="toolrow c-${k}"><span class="name">${ic(k)}<span>${NAME[k]}${{concert:'<small>Takes the colour of its sign</small>',check:'<small>No instrument, so no colour of its own</small>'}[k]||''}</span></span><span class="chip on"></span><span class="chip"></span></div>`).join('')}</section>`);
$$('.toolrow:not(.head)').forEach(r=>{const c=getComputedStyle(r),[t,f]=['--tool','--fill'].map(n=>c.getPropertyValue(n)),[a,b]=$$('.chip',r);
  a.innerHTML=`${hex(t)}<br>${ratio(t,'var(--color-surface)')}`;b.innerHTML=`${hex(f)}<br>${ratio('var(--color-on-fill)',f)}`});

/* ---------- type ---------- */
const typerow=(name,spec,h)=>`<div class="typerow"><div>${name}<br><span class="label">${spec}</span></div>${h}</div>`;
add('type',`<p class="spec">The phone's own font. Weights 400 and 500. Text grows with the system size up to 200 %.</p><div style="margin-top:var(--space-item)">
  ${typerow('Answer','72 on 72, weight 500, spacing −0.02 em. Tablet 112, short phone 56',`<div class="num" style="display:block">12.6</div>`)}
  ${typerow('Coordinates','48 on 56, weight 500, spacing −0.02 em. Tablet 88, short phone 40. Only the two lines of My location',part({},()=>pick(tool('location',TOOLS.location()),'.coords').replace('class="coords"','class="coords" style="justify-content:start"')))}
  ${typerow('Title','32 on 40, weight 500','<div style="font-size:var(--text-title);line-height:var(--line-title);font-weight:500">Microphone is off</div>')}
  ${typerow('Value','20 on 24','<div class="val">66.0<small>m</small></div>')}
  ${typerow('Body','16 on 24','<div>Sound and vibration</div>')}
  ${typerow('Label','13 on 16, quiet. Tool names on tiles use 500','<div class="label">Highest change</div>')}
  ${typerow('Digits','All digits have one width, so a live number never moves its unit','<div style="display:flex;gap:var(--space-major)"><div class="digits"><span>111.1</span><span>888.8</span></div><div><div class="digits loose" style="color:var(--color-text-muted)"><span>111.1</span><span>888.8</span></div><div class="label" style="margin-top:var(--space-tight)">Not this</div></div></div>')}</div>`);

/* ---------- spacing ---------- */
add('spacing',`<p class="spec">Seven gaps and no others. A gap inside a part is never larger than the gap around it.</p>
 <div class="shelf"><ul class="steps fig">${[['hair','Label to its value'],['tight','Icon to its word'],['tile','Between tiles, and inside a tile'],['item','Inside a group'],['group','Between groups, and between two actions'],['section','Between sections'],['major','Between tablet columns']].map(([n,u])=>`<li><span>${parseFloat(css('space-'+n))}</span><span style="width:${css('space-'+n)}"></span><span class="muted">${u}</span></li>`).join('')}
 </ul>${fig('One tile, twice its size',`<div class="marked" id="tile-gaps"><div class="double glance" style="display:block">${part({},()=>pick(light(),'.c-level'))}</div></div>`,342)}
 ${fig('One screen, Light',`<div class="marked" id="screen-gaps">${frame('home','Light, with its gaps marked')}</div>`,390)}</div>`);
/* A gap is measured on the real part, then marked. */
const gap=(at,x,y,w,h,n)=>at.insertAdjacentHTML('beforeend',`<span class="gap" style="left:${x}px;top:${y}px;width:${w}px;height:${h}px"><b>${Math.round(n)}</b></span>`);
function tileGaps(){const at=$('#tile-gaps'),o=at.getBoundingClientRect(),q=s=>{const r=$(s,at).getBoundingClientRect();return{x:r.x-o.x,y:r.y-o.y,r:r.right-o.x,b:r.bottom-o.y}};
  const t=q('.tile'),i=q('.name i'),w=q('.name span'),v=q('.val'),l=q('.val+.label'),d=q('.g');
  gap(at,t.x,i.y,i.x-t.x,i.b-i.y,(i.x-t.x)/2);gap(at,i.r,i.y,w.x-i.r,i.b-i.y,(w.x-i.r)/2);gap(at,i.x,t.y,i.r-i.x,i.y-t.y,(i.y-t.y)/2);
  gap(at,v.x,v.b,60,l.y-v.b,(l.y-v.b)/2);gap(at,d.r,d.y,t.r-d.r,d.b-d.y,(t.r-d.r)/2);gap(at,d.x,d.b,d.r-d.x,t.b-d.b,(t.b-d.b)/2)}
const inFrame=(f,s)=>{const r=(f.contentDocument.querySelector(s)??{getBoundingClientRect(){throw Error('no '+s)}}).getBoundingClientRect();return{x:r.x,y:r.y,r:r.right,b:r.bottom}};
function screenGaps(f){const at=$('#screen-gaps .phone'),q=s=>inFrame(f,s),W=f.clientWidth,a=q('.glance .c-level'),b=q('.glance .c-compass'),c=q('.glance .c-concert'),m=q('.modes'),u=q('.light .auto'),s=q('.slot'),d=q('.disc'),n=q('#switch');
  const v=(p,r,x=a.x,w=b.r-a.x)=>gap(at,x,p,w,r-p,r-p);
  gap(at,0,a.y,a.x,a.b-a.y,a.x);gap(at,b.r,a.y,W-b.r,a.b-a.y,W-b.r);gap(at,a.r,a.y,b.x-a.r,a.b-a.y,b.x-a.r);
  v(a.b,c.y);v(d.b,s.y,d.x,d.r-d.x);v(s.b,m.y);v(m.b,u.y);v(u.b,n.y)}

/* ---------- sizes ---------- */
const sizes=[['Smallest touch',48,48,'16px'],['Main action',160,56,'20px'],['Light button, phone',240,240,'50%'],['Light button, lit screen',160,160,'50%']];
const GLYPH={light:'flashlight_on',off:'flashlight_off',strobe:'bolt',sos:'sos',red:'nightlight_round',screen:'smartphone',level:'own: level',compass:'explore',concert:'music_note',magnetic:'own: magnet',mic:'mic',altitude:'terrain',vibration:'vibration',acceleration:'speed',location:'location_on',tuner:'own: tuning-fork',check:'fact_check',battery:'battery_full',low:'battery_alert',gps:'gps_fixed',rotation:'screen_rotation',gyro:'rotate_right',near:'back_hand',pressure:'compress',micoff:'mic_off',gpsoff:'location_off',back:'arrow_back',info:'info_outline',next:'chevron_right',more:'expand_more',ok:'check',tune:'tune',star:'star',star0:'star_border',add:'add',warn:'warning',error:'error_outline',sync:'sync'};
block('sizes','sizes','Sizes','Two different actions stand 24 apart. On a tablet the light button is as wide as its column, 316 on the smallest.',shelf(...sizes.map(([n,w,h,r])=>fig(n,`<div class="measure" style="width:${w}px;height:${h}px;border-radius:${r}">${w==h?w:h+' high'}</div>`,w<100?120:w))));
block('sizes','corners','Corners','One corner per kind of part.',shelf(fig('Tiles, panels, actions','<div class="measure" style="height:96px;border-radius:var(--radius-tile)">20</div>',160),fig('Bars and messages','<div class="measure" style="height:96px;border-radius:var(--radius-control)">16</div>',160),fig('Sheets, top corners','<div class="measure" style="height:96px;border-radius:var(--radius-sheet) var(--radius-sheet) 0 0">28</div>',160)));
block('sizes','icons','Icons','Material Icons, one weight, and three of our own in the same style: the level, the magnet and the tuning fork (assets/icons). 16 in a line of text, 20 in lists and names, 24 in bars, 64 on the light.',shelf(...[[16,'In text'],[20,'List'],[24,'Bar'],[64,'Light']].map(([s,n])=>fig(`${n}, ${s}`,`<i aria-hidden="true" style="font-size:${s}px">&#${IC.light};</i>`,72)))
 +`<ul class="icons" style="margin-top:var(--space-section)">${Object.entries(GLYPH).map(([k,n])=>`<li>${ic(k)}<small>${n}</small></li>`).join('')}</ul>`);

/* ---------- parts ---------- */
const P=(id,title,spec,...f)=>block('parts',id,title,spec,shelf(...f));
const lightOf=(st)=>part({mode:'normal',on:false,auto:10,left:582,...st},disc);
P('p-light','Light button','The one big control. 240 wide, on a tablet as wide as its column. A dark disc with a ring is off, a full disc is on. It is a switch: its name is the mode.',
  fig('Off',lightOf(),240),fig('On, no auto-off',lightOf({on:true,auto:0}),240),fig('On, with the time left',lightOf({on:true}),240),
  ...[['Pressed',false,'is-pressed'],['Pressed while on',true,'is-pressed'],['Focus',false,'is-focus']].map(([n,on,c])=>fig(n,`<div style="--size-light:160px">${part({mode:'normal',on},()=>state(disc(),c))}</div>`,160)));
P('p-light-modes','Light button in each mode','Shown at 160. The icon and the ring take the colour of the light it makes. Screen light and Red light then fill the screen.',
  ...['strobe','sos','red','screen'].flatMap(m=>{const n=MODES.find(x=>x[0]==m)[2],s=o=>`<div style="--size-light:160px">${lightOf({mode:m,on:o})}</div>`;return[fig(n+', off',s(false),160),fig(n+', on',s(true),160)]}));
const modeBar=()=>pick(light(),'.modes');
const noTorch=h=>{const t=document.createElement('template');t.innerHTML=h;$$('[data-val=normal],[data-val=strobe],[data-val=sos]',t.content).forEach(b=>b.remove());return t.innerHTML+'<div class="no-torch label">No torch on this device</div>'};
P('p-modes','Light modes bar','56 high, icon over word. Yellow, red and white are the light each mode makes. The row above it holds the options of the chosen mode and keeps its 48 when it is empty.',
  fig('All modes',part({mode:'strobe'},()=>`<div class="solo" style="display:grid">${`<div class="slot">${slotOf()}</div>`}${modeBar()}</div>`)),
  fig('No torch',part({mode:'red'},()=>`<div class="solo" style="display:grid"><div class="slot">${slotOf()}</div>${noTorch(modeBar())}</div>`)),
  fig('Focus',part({mode:'normal'},()=>state(modeBar(),'is-focus','[data-val=sos]'))));
P('p-options','Option of the chosen mode','One row, 48 high. SOS opens its text in a dialog.',
  ...[['strobe','Strobe'],['sos','SOS'],['red','Red light'],['screen','Screen light']].map(([m,n])=>fig(n,part({mode:m},()=>`<div class="slot">${slotOf()}</div>`))));

const one=(k,src=sensors)=>()=>pick(src(),'.tile.c-'+k);
const wrap=(h,css)=>`<div class="solo" style="${css}">${h}</div>`;
/* a few tiles of Sensors in their own places */
const some=(areas,h)=>`<div class="tiles" style="grid-template:none/1fr 1fr;grid-auto-rows:var(--size-tile);grid-template-areas:${areas}">${h}</div>`;
P('p-tile','Tool tile','Icon and full name, the value, then its own instrument in the rest of the tile. The whole tile opens the tool. Corners 20, 12 inside, 12 between. Under the finger a tile gets darker.',
  fig('The seven on Sensors: wide, small and tall. The row under them is Sensor check',part({},()=>pick(sensors(),'.tiles'))),
  fig('Magnetic field before Calibrate: the total field. After it: the change',`${part({},()=>some("'mag mag'",tile('magnetic',val('total','µT total'),'mag')))}<div style="height:var(--space-tile)"></div>${part({},()=>some("'mag mag'",pick(sensors(),'.c-magnetic')))}`),
  fig('On Light: 108 high, on a tablet like every other tile',`<div style="display:grid;gap:var(--space-section)">${part({},()=>`<div class="glance">${pick(light(),'.glance .c-level,.glance .c-compass')}</div>`)}
    <div><div class="label" style="margin-bottom:var(--space-tile)">Level reached</div>${part({pitch:.2,roll:.1},()=>`<div class="glance">${pick(light(),'.glance .c-level')}</div>`)}</div></div>`),
  fig('Off: no permission yet. A tap opens the gate',part({mic:false,gps:false},()=>some("'mic alt' 'tun alt' 'loc .' 'acc acc'",pick(sensors(),'.tile:is(.c-mic,.c-altitude,.c-tuner,.c-location,.c-acceleration)')))),
  fig('Updating: no reading yet. An old value stays until a new one comes',part({mic:false,gps:false},()=>some("'mic alt' 'vib alt'",tile('mic',WAIT,'mic','mic')+tile('altitude',WAIT,'alt')+tile('vibration',WAIT)))),
  fig('Tuner, no tone',wrap(part({quiet:true},one('tuner')),'--h:130px'),165),
  fig('Pressed',wrap(part({},()=>state(one('mic')(),'is-pressed','.tile')),'--h:130px'),165),fig('Focus',wrap(part({},()=>state(one('mic')(),'is-focus','.tile')),'--h:130px'),165));
const checkTile=(f=h=>h)=>()=>`<div class="tiles" style="grid-template:'chk' var(--size-touch)/1fr">${f(pick(sensors(),'.c-check'))}</div>`;
P('p-checkrow','Sensor check row','48 high, 56 on a tablet, the last row of Sensors. It counts the sensors that gave a reading. One this phone does not have is not counted. It opens Sensor check.',
  fig('One is still to test',part({},checkTile())),fig('Every sensor gave a reading',part({near:'Far'},checkTile())),fig('Some have no permission yet',part({mic:false,gps:false},checkTile())),
  fig('Pressed',part({},checkTile(h=>state(h,'is-pressed','.tile')))),fig('Focus',part({},checkTile(h=>state(h,'is-focus','.tile')))));
P('p-head','Heading of Sensors','48 high. The info button opens About, the one place for Privacy & data, support and the version.',
  fig('Normal',part({},()=>`<div class="sensors">${pick(sensors(),'.head')}</div>`)),fig('Focus',part({},()=>`<div class="sensors">${state(pick(sensors(),'.head'),'is-focus')}</div>`)));
const conc=()=>`<div class="glance">${pick(light(),'.c-concert')}</div>`;
P('p-concert','Concert mode tile','56 high, black. It shows the saved sign in its own colour, always as lamps.',
  fig('Saved sign',part({},conc)),fig('Short text, other colour',part({text:'ENCORE',ink:'#ffe14d'},conc)),fig('Long text gets smaller',part({text:'HAPPY BIRTHDAY MUM',ink:'#55d6f0'},conc)),fig('Focus',part({},()=>state(conc(),'is-focus','.tile'))));
const pager_=(st)=>part({page:0,...st},()=>`<nav class="pageswitch" aria-label="Pages" style="--at:${S.page}">${['Light','Sensors'].map((n,i)=>`<button data-page="${i}" ${S.page==i?'aria-current="page"':''} class="${S.on&&!i?'on':''}">${S.on&&!i?'Light on':n}</button>`).join('')}</nav>`);
P('p-switch','Page switch','56 high above the home bar. Tap, or swipe the pages. The mark follows the finger. A tablet shows both pages and no switch.',
  fig('Light',pager_()),fig('Sensors, the light is on',pager_({page:1,on:true})));
const topBar=(k,info,st)=>part(st||{},()=>`<div class="tool c-${k}">${bar(k,info)}</div>`);
P('p-bar','Tool top bar','56 high. Back, icon and full name, info, light. The light button uses the chosen mode, so the light is one tap away in every tool. 24 between actions.',
  fig('Light off',topBar('compass',true)),fig('Light on',topBar('altitude',true,{on:true})),fig('Concert mode has no info',topBar('concert',false)),fig('Focus',part({},()=>`<div class="tool c-mic">${state(bar('mic'),'is-focus','[data-do=info]')}</div>`)));

const answer=(k,st)=>part(st||{},()=>{const h=inTool(k,'.answer');return k=='level'&&isLevel()?h.replace('class="answer"','class="answer good"'):h});
P('p-answer','Big answer and its line','72 high, 112 on a tablet. The unit holds its place while the number changes. One line under it says what the number means, 20 high. Level means under 0.5 degrees, pitch and roll together. In tune means within 5 cents.',
  fig('A level is strong, the rest is quiet',answer('magnetic')),fig('Not level',answer('level')),fig('Level',answer('level',{pitch:.2,roll:.1})),fig('Compass',answer('compass')),
  fig('Tuner, in tune',answer('tuner')),fig('Too low',answer('tuner',{cents:-23})),fig('Too high',answer('tuner',{cents:23})),fig('No tone',answer('tuner',{quiet:true})),fig('My location, how sure it is on the line under it',answer('location')),
  fig('Sensor check',part({mic:false},()=>`<div class="tool check c-check">${pick(check(),'.answer')}</div>`)),
  fig('No reading yet',part({},()=>inTool('vibration','.answer').replace(/<span data-v="vib">.*?<\/span>/,'<span style="display:block;text-align:center">–</span>').replace(/<div class="word">.*<\/div>/,`<div class="word muted">Updating</div>`))));
const inst=(k,st)=>part(st||{},()=>inTool(k,'.inst'));
const row=n=>()=>{const i=CHECK.findIndex(c=>c[0]==n);return`<div class="tool check c-check"><ul>${checkRow(CHECK[i],i)}</ul></div>`};
P('p-inst','Instruments','Straight on the colour of the page, without a box, from edge to edge; words keep the page margin. An instrument takes the space that is left, at least 200 high, 176 on a short phone. The strip shows the last 60 seconds, now on the right.',
  fig('<b>Gauge over a strip.</b> The light band ends at the needle, its gaps are Weak to Very strong',inst('magnetic')),fig('<b>Bars.</b> Mirrored, the newest is white',inst('mic')),fig('<b>Hills and height scale.</b> Each hill has its name',inst('altitude')),
  fig('<b>Rings.</b> One for 3 seconds, the newest in the middle. Thick is strong',inst('vibration')),fig('<b>History</b>',inst('vibration',{view:{vibration:1}})),fig('<b>Frequency.</b> The strongest is white',inst('vibration',{view:{vibration:2}})),fig('<b>Gauge with zero in the middle</b>',inst('acceleration')),fig('<b>Speed</b>',inst('acceleration',{view:{acceleration:1}})),
  fig('<b>Height scale</b> in the tile. The scale moves, the mark stays',wrap(part({},one('altitude')),'--h:272px'),165),
  fig('<b>Level.</b> The rings are 5 and 10 degrees',inst('level'),300),fig('<b>Level, reached</b>',inst('level',{pitch:.2,roll:.1}),300),fig('<b>Compass.</b> The rose turns, the mark stays, only north is bright. The arc is the angle from north. The dot shows tilt',inst('compass'),300));
P('p-tuner','Tuner gauge','From 50 cents too low to 50 too high, a tick every 5. The green part is in tune, 5 cents to each side. Under the gauge stand the last 10 seconds of the same needle: high is too high, now on the right.',
  fig('In tune',inst('tuner')),fig('Too low',inst('tuner',{cents:-23})),fig('No tone: no needle, the line stops',inst('tuner',{quiet:true})));
P('p-location','Location dial','You are in the middle, north is up. The disc is as wide as the phone is unsure, the outer ring is a round number of metres. The arrow shows where you move, not where the phone points. No map.',
  fig('Accurate, within 6 m',inst('location')),fig('Rough, within 65 m',inst('location',{sig:{fix:[65,.4,15]}})));
P('p-facts','Facts','Two or three, centred, 13 over 16. The name is quiet, the value is not.',
  fig('Two',part({},()=>inTool('mic','.facts'))),fig('Three',part({},()=>inTool('vibration','.facts'))),fig('Large, Spirit level only',part({},()=>inTool('level','.facts'))));
const sl=(cls='')=>()=>{const h=`<div class="tool c-magnetic">${slide('Sensitivity','sens',10,200,5,'Sensitivity')}</div>`;return cls?state(h,cls,'input'):h};
P('p-slider','Slider','48 high, knob 24. The name on the left, the value on the right. It snaps to whole steps. More is always to the right: a higher sensitivity reacts to smaller changes. It takes the tool colour, or yellow for the light.',
  fig('Flashes, 1 to 20 Hz',part({mode:'strobe'},()=>slot())),fig('Sensitivity, 10 to 200 by 5',part({sens:160},sl())),fig('Lowest',part({sens:10},sl())),fig('Highest',part({sens:200},sl())),fig('Focus',part({sens:160},sl('is-focus'))));
const swi=(on,extra='',cls='c-magnetic',label='Sound and vibration')=>`<div class="tool ${cls}"><button class="sr ${extra}" role="switch" data-do="toggle" data-val="alert" aria-checked="${on}">${label}</button></div>`;
P('p-toggle','Switch','The whole row is the switch, 48 high. It works at once.',
  fig('On',part({alert:true},()=>swi(S.alert))),fig('Off',part({alert:false},()=>swi(S.alert))),fig('Focus',part({},()=>swi(S.alert,'is-focus'))),
  fig('Not available',`<button class="sr" role="switch" aria-checked="false" aria-disabled="true" aria-describedby="why-beat">Follow the beat</button><div class="why" id="why-beat">Microphone is off</div>`));
P('p-seg','Segmented bar','48 high. Two to six words. The chosen one has a raised ground. Arrow keys move the choice.',
  fig('Two',part({view:{}},()=>`<div class="tool c-vibration">${tabs('vibration',['History','Frequency'])}</div>`)),
  fig('Three, in a sheet',part({},()=>`<div style="background:var(--color-surface);padding:var(--space-item);border-radius:var(--radius-sheet)"><div class="choice" style="background:var(--color-background)" role="radiogroup" aria-label="Effect">${['None','Pulse','Sparkle'].map(e=>radio('effect',e,e)).join('')}</div></div>`)),
  fig('Six',part({},()=>pick(concert(),'.styles'))),fig('Focus',part({view:{}},()=>state(`<div class="tool c-vibration">${tabs('vibration',['History','Frequency'])}</div>`,'is-focus','[data-val="1"]'))));
const btn=(h,c='c-magnetic')=>`<div class="tool ${c}">${h}</div>`;
P('p-button','Buttons','56 high, corners 20. One filled button at most, on the right, near the thumb. Quiet on the left, 24 between.',
  fig('Normal',part({},()=>btn(`<div class="acts">${RESET}${calib('calMag')}</div>`))),fig('Pressed',part({},()=>btn(`<div class="acts">${state(RESET,'is-pressed')}${state(calib('calMag'),'is-pressed')}</div>`))),
  fig('Focus',part({},()=>btn(`<div class="acts">${RESET}${state(calib('calMag'),'is-focus')}</div>`))),fig('Done, for 1.4 seconds',part({},()=>btn(`<div class="acts">${RESET}${act('Calibrated','x','main')}</div>`))),
  fig('Not available, with its reason',btn(off('Match GPS','Waiting for GPS'),'c-altitude')),fig('Compass while it calibrates',part({},()=>btn(act('Finish','x','main'),'c-compass'))),
  fig('Second action of a gate',btn('<button class="link" style="width:100%;text-align:center">Open app settings</button>')));
P('p-row','Row of Sensor check','56 high, a line between. Icon in the colour of the tool that uses the sensor, name, what the reading means, the reading. A row with more to show opens under itself, one at a time. Works means a reading came, not that it is exact.',
  fig('Works',part({open:null},row('Pressure'))),fig('Open, with its chart',part({open:1},row('Total magnetic field'))),fig('Open, two lines',part({open:5},row('Orientation'))),fig('Open, with the place',part({open:3},row('GPS'))),
  fig('To test: it says what to do',part({},row('Proximity'))),fig('Tested, nothing to open',part({near:'Far'},row('Proximity'))),fig('Off: a tap asks for the permission',part({mic:false},row('Sound pitch'))),fig('Not on this phone',part({lacks:['gyro']},row('Gyroscope'))),
  fig('Low battery',part({low:true},row('Battery'))),fig('Pressed',part({},()=>state(row('Pressure')(),'is-pressed'))),fig('Focus',part({},()=>state(row('Pressure')(),'is-focus'))));
const page_=f=>part({},()=>`<div class="tool c-concert">${f(pick(concert(),'[data-do=templates]'))}</div>`);
P('p-linkrow','Page row','56 high, a line above. The arrow means it opens something. A row without one only tells or lets you copy.',
  fig('Opens a sheet',page_(h=>h)),fig('With a value',part({},()=>inTool('altitude','.link-row'))),fig('Only tells','<div class="link-row"><span>Version</span><span class="muted">1.1.10</span></div>'),fig('Pressed',page_(h=>state(h,'is-pressed'))),fig('Focus',page_(h=>state(h,'is-focus'))));
const swRow=(cols,sel)=>()=>`<div class="cols" role="radiogroup" aria-label="Colour" style="--ring:var(--color-background);margin:0">${cols()}</div>`;
P('p-swatch','Colour choice','A dot 28 wide in a 48 target. The last one, a ring with a plus, opens the colour picker.',
  fig('Screen light',part({mode:'screen'},()=>slot())),fig('Own colour chosen',part({mode:'screen',custom:true,hue:28,strength:70,value:90},()=>slot())),fig('Concert mode',part({},swRow(()=>swatches(INKS,S.ink,S.inkCustom,'ink',S.inkHue)))));
const litPart=(mode,panel)=>part({mode,panel,on:true,color:'#ffd9a0'},()=>`<div class="screen" style="height:500px">${lit().replace(/top:[\d.]+px/,'top:28%').replace('class="lit"',`class="lit ${mode=='red'?'night':''}"`)}</div>`);
P('p-lit','Lit screen and its options','The light fills the screen. Turn off stays where the light button was. The round button opens the options; an outside tap or Escape closes them. In red light every control is red.',
  fig('Screen light',litPart('screen',false)),fig('Screen light, options open',litPart('screen',true)),fig('Red light, options open',litPart('red',true)));
const scr=h=>`<div class="screen">${h}</div>`;
P('p-gate','Permission gate','Same skeleton as the tool: title, instrument, one reason, one action. It asks only after a tap. When the phone no longer asks, Open app settings is the way.',
  ...[['mic','mic','Microphone'],['mic','tuner','Microphone, for the Tuner'],['gps','altitude','Location'],['gps','location','Location, for My location']].map(([need,k,n])=>fig(n,part({[need]:false},()=>scr(S[need]?tool(k,TOOLS[k]()):gate(need,k))))));
P('p-none','Sensor not available','On Sensors, a missing sensor has no tile. Sensor check lists it as Not on this phone. A tool that is opened anyway says so. No button, because no action can help. Back is in the bar.',
  fig('The phone has no such sensor',part({},()=>scr(missing('magnetic',false)))),fig('No reading after 3 seconds. The tool starts by itself when one comes',part({},()=>scr(missing('vibration',true)))));

/* ---------- dialogs and messages ---------- */
add('dialogs',`<section class="block" id="d-rules"><h3>One container for all</h3><dl class="rules">
  ${[['Place','Phone: at the bottom, full width, top corners 28. Tablet: in the middle, 560 wide, all corners 28.'],['Inside','24 on the sides and top. Title 20, then 12, then the text in quiet 16. At most 85 % of the height; then the text scrolls and the buttons stay.'],
     ['Buttons','A question: Cancel on the left, the action on the right, equal width, 24 between, 24 above. A sheet: one Done. A list of choices closes on the choice.'],['Close','A tap outside, Escape and the phone Back all close the top one and mean Cancel. Focus returns to what opened it.'],
     ['One at a time','No dialog on a dialog. The next one takes its place and has a back arrow.'],['Keyboard','The sheet stands on the keyboard, its buttons stay in view.'],['Large text','When two buttons no longer fit, they stack: the action first, Cancel under it.'],['Focus','A question starts on Cancel, a text dialog in its field, a list on the chosen row.']].map(([t,d])=>`<div><dt>${t}</dt><dd>${d}</dd></div>`).join('')}</dl></section>`);
/* A copy in the page, and a button that opens the real one at this window's width */
const copy=(name,o={},st={})=>using(st,()=>{dlg.showModal=()=>{};const r=route;route=o.tool||'home';LAYER[name]();route=r;const h=`<div class="copy"><dialog open inert class="${dlg.className}">${dlg.innerHTML.replace(/ id="[^"]*"/g,'')}</dialog></div>`;delete dlg.showModal;dlg.innerHTML='';return h});
const layerFig=(label,name,o={},st)=>fig(label,copy(name,o,st)+(st?'':`<button class="act" data-open="${name}" data-tool="${o.tool||'home'}">Open</button>`),390);
const D=(id,title,spec,...f)=>block('dialogs',id,title,spec,shelf(...f));
D('d-strobe','Strobe warning','Once, before the first strobe start, then never again. Start turns the light on. The beat strobe of Concert mode uses the same words.',layerFig('Warning','strobe'));
D('d-sos','Text dialog, SOS message','A to Z, 0 to 9 and spaces, at most 20. Letters turn into capitals. Save is off while the text cannot flash, and says why. Reset shows only when the text is not SOS.',layerFig('SOS message','sos'),layerFig('A letter that cannot flash','sos',{},{sos:'HELP!'}),layerFig('Empty','sos',{},{sos:''}));
D('d-confirm','Problem with a way out','For a save that failed. Never for a normal action: Reset and Calibrate do not ask.',layerFig('Not saved','unsaved'));
D('d-about','About sheet','Behind the info button of Sensors. Privacy & data comes first and keeps this name. The switch works at once. The line under it keeps its height, so nothing moves.',layerFig('Off','about'),layerFig('On','about',{},{share:true}),layerFig('Saving','about',{},{saving:true}),layerFig('Not saved','about',{},{failed:true}));
D('d-about-texts','What is shared and Privacy policy','Each takes the place of About. The arrow and Escape go back to it. The text scrolls, the arrow and Done stay. The full policy of the app goes here.',layerFig('What is shared','shared'),layerFig('Privacy policy','policy'));
D('d-auto','Auto-off menu','Row 56 high. A tap chooses and closes. The time left then shows on the light button.',fig('The row on Light, 48 high',part({},()=>pick(light(),'.auto'))),layerFig('10 min chosen','autoOff'));
D('d-sheet','Option sheets','For settings that are not needed every time.',layerFig('Altitude calculator','altMore',{tool:'altitude'}),layerFig('Templates. The star keeps one on top','templates',{tool:'concert'}),layerFig('Info of a tool','info',{tool:'magnetic'}));
D('d-concert','Options of Concert mode','The screen behind these sheets stays bright and the preview stays in view, so you see each change. The app has more rows here than the drawing: the options of the chosen style, the colour mode, the background and the beat. Its effects are None, Pulse and Sparkle.',
  fig('Motion and size, over the setup screen',`<div class="overlap">${part({},()=>scr(concert()))}${copy('advanced',{tool:'concert'})}</div><button class="act" data-open="advanced" data-tool="concert">Open</button>`,390));
D('d-colour','Colour picker','One for the whole app: three sliders. The quick colours are on the screen it opens from; only the background of the Concert sign has its quick colours here. Colour sets the hue, Strength goes from white to pure, Brightness from black. The dot shows the result. It works at once.',layerFig('Custom colour','colour'),layerFig('A stronger colour','colour',{},{hue:4,strength:78,value:96}));
const SAY={done:'Calibrated. Sea level 1012.7 hPa',note:'Light turned off after 10 min',error:'Not enough turning. Try again.'};
D('d-message','Message at the bottom','342 wide on a phone, at most 400, corners 16. It stands 16 above the page switch or the buttons, never on them. It stays 4 seconds, an error 6. A tap closes it. A Calibrate button that says Calibrated needs no message as well.',
  ...[['done','Done'],['note','It happened by itself'],['error','Error']].map(([k,n])=>fig(n,msg(k,SAY[k]).replace(' role="alert"','')+`<button class="act" data-say="${k}">Show</button>`)));
document.addEventListener('click',e=>{const b=e.target.closest('[data-open],[data-say]');if(!b||b.closest('.part'))return;const d=b.dataset;d.say?say(d.say,SAY[d.say]):openLayer(d.open,{tool:d.tool})});

/* ---------- motion ---------- */
const MOVE={}, move=(id,title,time,calmTo,stage,play,label='Play')=>{MOVE[id]=play;return`<section class="move" id="m-${id}"><div><h3>${title}</h3><p>${time}</p><p class="label">Less motion: ${calmTo}</p></div><div class="stagebox">${stage}</div><button class="act" data-move="${id}" aria-label="${label} ${title}">${label}</button></section>`};
const idx=id=>+$(`#m-${id} .part`).dataset.part, tap=(id,sel)=>$(sel,$('#m-'+id)).click();
const curve='cubic (0.3, 0.7, 0.2, 1)';
add('motion',`<p class="spec">Four times: press ${ms('press')} ms, small moves and leaving ${ms('small')} ms, a change of screen ${ms('time')} ms, less motion ${ms('fade')} ms. One curve: ${curve}. Nothing bounces. The light itself never waits for motion.</p>
 <div class="motion-head"><button class="sr" role="switch" id="less" aria-checked="${calm}">Less motion</button></div><div class="moves">`+[
 move('press','Press',`${ms('press')} ms, ease out. A tile and a light that is on get darker, every other ground gets lighter. Nothing shrinks`,'the same',part({},()=>btn(`<div class="acts">${RESET}${act('Stop','x')}</div>`)),async()=>{for(const b of $$('#m-press .part .act')){b.classList.add('is-pressed');await wait(300);b.classList.remove('is-pressed');await wait(150)}}),
 move('light','Light on and off',`On in 460 ms: the switch slides up, the light pours out of the glass and fills the disc, three rays shoot out. Off in 280 ms. While on, the strobe icon blinks slower than three times a second and the SOS marks light up in turn`,`fade, ${ms('fade')} ms`,`<div style="display:grid;justify-items:center;--size-light:160px">${lightOf()}</div>`,async()=>{tap('light','.disc');await wait(900);tap('light','.disc')}),
 move('seg','Segmented bar',`${ms('small')} ms, the curve. The ground slides, the words stand still`,`fade, ${ms('fade')} ms`,part({mode:'normal'},modeBar),()=>{const b=$$('#m-seg [role=radio]'),n=b.findIndex(x=>x.ariaChecked=='true');b[(n+2)%5].click()}),
 move('row','Row opens',`Open ${ms('time')} ms, close ${ms('small')} ms, the curve. The arrow turns with it`,`fade, ${ms('fade')} ms`,`<div style="height:200px">${part({open:null},row('Total magnetic field'))}</div>`,async()=>{tap('row','.row');await wait(1200);tap('row','.row')}),
 move('sheet','Sheet and dialog',`In ${ms('time')} ms, out ${ms('small')} ms, the curve. Phone: from the bottom. Tablet: fade and grow from 96 %`,`fade, ${ms('fade')} ms`,'<div class="muted">Opens over this page and closes by itself.</div>',async()=>{openLayer('autoOff');await wait(1200);if(dlg.dataset.layer=='autoOff')dlg.close()}),
 move('msg','Message',`In ${ms('time')} ms, 16 up with a fade. Out ${ms('small')} ms, fade only`,`fade, ${ms('fade')} ms`,msg('done','Calibrated'),()=>say('done','Calibrated',1400)),
 move('level','Level reached',`${ms('small')} ms. Dot, ring and word turn green together, with one short tap of the phone. No motion back`,'the colour changes at once',part({pitch:5,roll:1},()=>{const h=inTool('level','.answer,.inst');return isLevel()?h.replace('class="answer"','class="answer good"'):h}),async()=>{
   const i=idx('level'),st=parts[i].st;let was=false;st.pitch=5;st.roll=1;repaint(i);await tween(900,p=>{st.pitch=5-4.9*p;st.roll=1-.95*p;const now_=using(st,isLevel);if(now_!=was){was=now_;repaint(i);
     if(!less())for(const [e,from,to] of [['.inst','--color-on-fill','--color-good-on-fill'],['.answer','--color-text','--color-good']]){const el=$('#m-level '+e),c=css(to.slice(2));tween(ms('small'),q=>el.style.setProperty('--color-good',`color-mix(in srgb,${c} ${q*100}%,${css(from.slice(2))})`))}}else refresh(box(i))},'ease-in-out')}),
 move('live','Live number and needle','The number changes 10 times a second with no motion. The needle glides 100 ms to each new reading, in a straight line','the needle jumps to each reading',part({sig:{head:[273,0,12]}},()=>inTool('compass','.answer,.inst')),async()=>{
   const i=idx('live'),st=parts[i].st,to=h=>{st.sig.head=[h,0,12]};let from=273;for(let n=1;n<=24;n++){const next=273+36*Math.sin(Math.min(1,n/20)*Math.PI)+2*Math.sin(n*2.1)*(n<20),num=$('#m-live [data-v]');
     to(next);num.textContent=V[num.dataset.v]();const g=$('#m-live [data-g]'),draw_=()=>g.innerHTML=G[g.dataset.g](g.clientWidth,g.clientHeight);if(less()){draw_();await wait(100)}else{const a=from;await tween(100,p=>{to(a+(next-a)*p);draw_()},'linear')}from=next}}),
 ].join('')+`<section class="move" id="m-screen"><div><h3>Page swipe, tile to tool and back</h3><p>${ms('time')} ms, the curve. The page and its mark follow the finger, then settle. A tile grows into its tool and shrinks back into its place.</p><p class="label">Less motion: fade, ${ms('fade')} ms</p></div><div class="stagebox">${frame('home','The app, for motion','small',true)}</div><div class="acts" style="margin:0"><button class="act" data-move="page">Swipe page</button><button class="act" data-move="tool">Open and back</button></div></section></div>`);
const app=()=>{const f=$('#m-screen iframe');return{w:f.contentWindow,d:f.contentDocument}};
const fadeApp=()=>app().d.body.animate([{opacity:0},{opacity:1}],{duration:ms('fade')});
MOVE.page=async()=>{const {d}=app(),p=d.querySelector('#pager'),to=p.scrollLeft>10?0:p.clientWidth,a=p.scrollLeft;p.style.scrollSnapType='none';
  if(less()){p.scrollLeft=to;fadeApp()}else await tween(ms('time'),q=>p.scrollLeft=a+(to-a)*q);p.style.scrollSnapType=''};
MOVE.tool=async()=>{const {d,w}=app();if(d.querySelector('#over').innerHTML)return;const p=d.querySelector('#pager');if(p.scrollLeft<10){await MOVE.page();await wait(300)}
  const nav_=(sel)=>{d.querySelector(sel).click();if(less())fadeApp()};nav_('.tiles .c-magnetic');await wait(1300);nav_('#over [data-do=back]')};
let busy=false;
document.addEventListener('click',async e=>{
  if(e.target.closest('#less')){const on=!less();document.documentElement.classList.toggle('less',on);$('#less').ariaChecked=on;
    $('#m-screen iframe').src=`${DRAWING}${on?'?still':''}`;return} // never #home: the frame would scroll this page to itself
  const b=e.target.closest('[data-move]');if(!b||busy)return;busy=true;try{await MOVE[b.dataset.move]()}finally{busy=false}});

/* ---------- three screens, every part named ---------- */
const PINS={light:[['.glance','Tool tiles','p-tile'],['.glance .c-concert','Concert mode tile','p-concert'],['.disc','Light button, on with the time left','p-light'],['.slot','Option of the chosen mode','p-options'],['.modes','Light modes bar','p-modes'],['.light .auto','Auto-off row, opens its menu','d-auto'],['#switch','Page switch, the light is on','p-switch']],
  sensors:[['.head','Heading, its button opens About','p-head'],['.tiles .c-magnetic','Tool tile','p-tile'],['.tiles .c-tuner','Tuner tile, its scale','p-tuner'],['.tiles .c-check','Sensor check row','p-checkrow'],['#switch','Page switch','p-switch']],
  magnetic:[['.bar','Tool top bar','p-bar'],['.answer','Big answer and its line','p-answer'],['.inst','Instrument panel, chart with bands','p-inst'],['.facts','Facts','p-facts'],['#over .opt','Slider','p-slider'],['#over .sr','Switch','p-toggle'],['.acts','Quiet and main button','p-button']]};
const pair=(id,title,r)=>`<section><h3 style="margin-bottom:var(--space-item)">${title}</h3><div class="pairing" id="pins-${id}">${frame(r,title)}<ol class="legend">${PINS[id].map(([,n,to],i)=>`<li><span>${i+1}</span><a href="#${to}">${n}</a></li>`).join('')}</ol></div></section>`;
add('screens',`<div class="screenpair">${pair('light','Light','light-on')}${pair('sensors','Sensors','sensors')}${pair('magnetic','Magnetic field','magnetic')}</div>`);
function pins(id,f){const at=$(`#pins-${id} .phone`);PINS[id].forEach(([s],i)=>{const q=inFrame(f,s),c=s=='.glance'?inFrame(f,'.glance .c-level'):q;at.insertAdjacentHTML('beforeend',`<span class="pin" style="top:${(c.y+c.b)/2-(s=='#switch'?16:0)}px">${i+1}</span>`)})}
const loaded=(sel,f)=>{const i=$(sel+' iframe'),run=async()=>{await i.contentDocument.fonts.ready;f(i)};i.contentDocument?.readyState=='complete'&&i.contentWindow.location.href!='about:blank'?run():i.addEventListener('load',run,{once:true})};

/* ---------- jump list ---------- */
for(const s of ['parts','dialogs','motion'])$(`#jump [href="#s-${s}"]`).insertAdjacentHTML('afterend',$$(`#s-${s} [id]:is(.block,.move)`).map(b=>`<a class="sub" href="#${b.id}">${$('h3',b).textContent}</a>`).join(''));
/* The address keeps the place, without waking the drawing's own routes. */
document.addEventListener('click',e=>{const a=e.target.closest('a[href^="#"]');if(!a)return;e.preventDefault();const t=$(a.getAttribute('href'));t.scrollIntoView({behavior:less()?'instant':'smooth'});t.tabIndex=-1;t.focus({preventScroll:true});history.replaceState(history.state,'',a.getAttribute('href'))});
const seen_=new IntersectionObserver(es=>es.forEach(e=>{if(e.isIntersecting)$$('#jump a').forEach(a=>a.toggleAttribute('aria-current',a.getAttribute('href')=='#'+e.target.id))}),{rootMargin:'-10% 0px -85% 0px'});
$$('#doc>section').forEach(s=>seen_.observe(s));

document.fonts.ready.then(()=>{parts.forEach((_,i)=>repaint(i));tileGaps();document.documentElement.dataset.ready='1'});
loaded('#screen-gaps',screenGaps);for(const id in PINS)loaded('#pins-'+id,f=>pins(id,f));
if(location.hash.length>2)requestAnimationFrame(()=>document.getElementById(location.hash.slice(1))?.scrollIntoView());
