// Piezas comunes, con las medidas y colores de lib/core/admin_ui.dart, admin_hero.dart y admin_panel.dart.
const h=t=>String(t??'').replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const mil=n=>String(Math.round(Math.abs(n))).replace(/\B(?=(\d{3})+(?!\d))/g,'.');
const $m=n=>n==null?'Sin precio todavía':typeof n==='string'?n:S.red&&S.zona==='Trinidad'?(n<0?'-':'')+'Bs '+String(Math.round(Math.abs(n)/50)/2).replace('.',','):(n<0?'-':'')+'CLP '+mil(n);
const ic=(n,z,c)=>`<i class="ic" aria-hidden="true" style="${z?`font-size:${z}px;`:''}${c?`color:${c}`:''}">${IC[n]?`&#${IC[n]};`:'?'}</i>`;
let W=true;                                   // true = dibujando la vista web
const act=(a,d)=>` data-a="${h(a)}"${d?' disabled':''}`;
// b('clase|icono|Texto|accion|x') · clases: f lleno, o borde, t texto, r rojo, ro borde rojo, am ámbar, ver verde; s chico; x = desactivado
const b=s=>{const[k,i,t,a,d]=s.split('|');return`<button class="bt ${k}"${act((a||'cl').replaceAll('~','|'),d)}>${i?ic(i):''}<span>${h(t)}</span></button>`};
const bs=(...xs)=>`<div class="wr">${xs.filter(Boolean).map(b).join('')}</div>`;
const ib=(i,t,a,c)=>`<button class="ib" title="${h(t)}" aria-label="${h(t)}"${act(a)}>${ic(i,0,c)}</button>`;
const chip=(t,c,i)=>`<span class="ch"${c?` style="background:${c}1c;color:${c}"`:''}>${i?ic(i):''}${h(t)}</span>`;
const VE='#14804a',AM='#b54708',RO='#d92d20',AZ='#2563eb',MO='#7c3aed',GR='#64748b';
const key=l=>S.k+'·'+l;
const gv=(l,d)=>S.v[key(l)]??d;
const F=(l,v='',o={})=>{const k=key(l),val=S.v[k]??v,p=` data-f="${h(k)}" placeholder="${h(o.p||'')}"${o.ro?' disabled':''}${o.live?' data-live="1"':''}`;return`<label class="fl ${o.w||o.r?'w':''}">${o.r?`<textarea rows="${o.r}"${p}>${h(val)}</textarea>`:`<input type="${o.pw?'password':'text'}" value="${h(val)}"${p}>`}<span>${h(l)}</span>${o.h?`<small>${h(o.h)}</small>`:''}</label>`};
const Se=(l,op,v,o={})=>{const k=key(l),val=S.v[k]??v??op[0];return`<label class="fl ${o.w?'w':''}"><select data-f="${h(k)}" data-live="1">${op.map(x=>`<option${x===val?' selected':''}>${h(x)}</option>`).join('')}</select><span>${h(l)}</span>${o.h?`<small>${h(o.h)}</small>`:''}</label>`};
const on=(l,d)=>S.v[key(l)]??!!d;
const Tg=(l,sub,d,o={})=>{const v=on(l,d);return`<div class="tg w"><span>${h(l)}${sub?`<small>${h(sub)}</small>`:''}</span><button class="sw ${v?'on':''}" role="switch" aria-checked="${v}" aria-label="${h(l)}"${act('t:'+key(l)+':'+(d?1:0),o.d)}></button></div>`};
const Ck=(l,sub,d,o={})=>{const v=on(l,d);return`<button class="tg w" style="width:100%"${act('t:'+key(l)+':'+(d?1:0),o.d)}><i class="ck ${v?'on':''}">${v?ic('check_rounded'):''}</i><span>${h(l)}${sub?`<small>${h(sub)}</small>`:''}</span></button>`};
const Ra=(n,op,d)=>op.map(x=>{const v=gv(n,d??op[0])===x;return`<button class="tg" style="width:100%"${act('v:'+key(n)+'='+x)}><i class="ck rd ${v?'on':''}">${v?ic('circle'):''}</i><span>${h(x)}</span></button>`}).join('');
const fs=(...x)=>`<div class="fs">${x.join('')}</div>`;
const pl=(n,op,d,o={})=>`<div class="${o.des?'des':'wr'}">${op.map(x=>{const[t,i,c]=Array.isArray(x)?x:[x];const v=gv(n,d||(Array.isArray(op[0])?op[0][0]:op[0]))===t;return`<button class="pl ${v?'on':''}" aria-pressed="${v}"${act('v:'+key(n)+'='+t)}>${c?`<i class="p" style="background:${c}"></i>`:''}${i?ic(i):''}${h(t)}</button>`}).join('')}</div>`;
const tabs=(n,op,d)=>`<div class="tabs" role="tablist">${op.map(x=>{const[t,i]=Array.isArray(x)?x:[x];const v=gv(n,d||(Array.isArray(op[0])?op[0][0]:op[0]))===t;return`<button role="tab" aria-selected="${v}" class="${v?'on':''}"${act('v:'+key(n)+'='+t)}>${i?ic(i):''}${h(t)}</button>`}).join('')}</div>`;
const card=(x,o={})=>`<div class="card ${o.c||''}" style="${o.s||''}">${x}</div>`;
const tit=(t,s,der)=>`<div class="cab2" style="margin-bottom:10px"><div><div class="st">${h(t)}</div>${s?`<div class="sub">${h(s)}</div>`:''}</div>${der||''}</div>`;
const hero=(t,s,o={})=>`<div class="hero"><span class="cu">${ic(o.i||'bolt_rounded',25)}</span><div><h2>${h(t)}${o.b?`<span class="bdg">${h(o.b)}</span>`:''}</h2><p>${h(s)}</p></div>${o.a||''}</div>`;
const ph=(t,s,...x)=>`<div class="cab2"><div><h2>${h(t)}</h2><p>${h(s)}</p></div>${x.filter(Boolean).map(y=>y[0]==='<'?y:b(y)).join('')}</div>`;
const TON={az:['#e1ecff','#2563eb'],ve:['#ddf8ea','#0f9f68'],na:['#ffeed0','#b45309'],mo:['#ede5ff','#7c3aed'],ro:['#ffe7e7','#dc2626']};
const mt=(t,v,i,c='az',f='')=>`<div class="mt" style="border-color:${TON[c][1]}29"><span class="cu" style="background:${TON[c][0]}">${ic(i,19,TON[c][1])}</span><div class="v">${h(v)}</div><div class="l">${h(t)}</div><small>${h(f)}</small></div>`;
const sm=(t,v,i,c=AZ)=>`<div class="sm"><div class="l">${i?ic(i,16,c):''}${h(t)}</div><div class="v">${h(v)}</div></div>`;
const g=(n,xs,c='')=>`<div class="g g${n} ${c}">${xs.join('')}</div>`;
const li=(i,t,s,der='',a,o={})=>`<${a?'button':'div'} class="li ${o.env?'env':''}"${a?act(a):''}>${i?`<span class="ci ${i.length<3?'re':''}">${i.length<3?h(i):ic(i,19)}</span>`:''}<span class="x"><span class="t" style="display:block">${h(t)}</span>${s?`<span class="s">${h(s)}</span>`:''}</span>${der}</${a?'button':'div'}>`;
const oc=(i,t,s,ce,a)=>`<${a?'button':'div'} class="oc"${a?act(a):''}><span class="ci">${ic(i,20)}</span><span class="x"><span class="t" style="display:block">${h(t)}</span><span class="s">${h(s)}</span></span><span class="ce">${ce.map(([l,v])=>`<span><small>${h(l)}</small><b>${h(v)}</b></span>`).join('')}</span>${a?ic('open_in_new_rounded',18,GR):''}</${a?'button':'div'}>`;
const tb=(cs,fs2,o={})=>`<div class="tbw"><table class="tb" style="--mw:${W?0:(o.w||620)}px"><thead><tr>${cs.map(c=>`<th>${h(c)}</th>`).join('')}</tr></thead><tbody>${fs2.map(f=>`<tr>${f.map(c=>`<td>${String(c)[0]==='<'?c:h(c)}</td>`).join('')}</tr>`).join('')}</tbody></table></div>`;
const nota=(t,c='',i='info_outline_rounded')=>`<div class="nota ${c}">${ic(i,19)}<span>${t[0]==='<'?t:h(t)}</span></div>`;
const vac=(t,i='inbox_outlined')=>card(`<div style="text-align:center;padding:18px">${ic(i,34,'#98a2b3')}<div style="margin-top:8px;color:var(--mu)">${h(t)}</div></div>`);
const ig=xs=>`<div class="ig">${xs.map(([l,v])=>`<div><small>${h(l)}</small><b>${h(v)}</b></div>`).join('')}</div>`;
const sec=(t,i,x)=>`<div class="sec"><h4>${ic(i)}${h(t)}</h4>${x}</div>`;
const br=(l,v,w)=>`<div class="br"><span>${h(l)}</span><i style="--w:${w}%"></i><b>${h(v)}</b></div>`;
const menu=(id,xs,ico='more_vert_rounded',t='Acciones')=>`<span class="rel">${ib(ico,t,'m:'+id)}${S.mn===S.vw+id?`<div class="mn">${xs.map(x=>{const[i,l,a,c]=x.split('|');return`<button${act((a||'mx').replaceAll('~','|'))}${c?` style="color:${c}"`:''}>${i?ic(i,18):''}${h(l)}</button>`}).join('')}</div>`:''}</span>`;
const buscar=(t='Buscar',o)=>`<div style="flex:1 1 220px">${F(t,'',{live:1,...o})}</div>`;
const pag=(...x)=>`<div class="scr" data-k="scr"><div class="pag">${x.filter(Boolean).join('')}</div></div>`;
// Mapa dibujado: calles de muestra. px=[x%,y%,color,icono o letra,accion]
const mapa=(alto,px=[],ruta='',o={})=>`<div class="mapa" style="${alto?`height:${alto}px`:''}"><svg viewBox="0 0 400 300" preserveAspectRatio="none"><rect width="400" height="300" fill="#eef1f5"/><path d="M0 0H52C44 90 66 190 40 300H0Z" fill="#cfe3f5"/><g stroke="#fff" stroke-width="7" fill="none"><path d="M40 60H400M50 130H400M46 205H400M44 262H400M110 0V300M185 0V300M262 0V300M335 0V300"/></g><g stroke="#fff" stroke-width="3" fill="none"><path d="M50 95H400M50 168H400M48 235H400M148 0V300M223 0V300M298 0V300M370 0V300"/></g><path d="M60 0C70 100 78 200 62 300" stroke="#f7d9a0" stroke-width="9" fill="none"/>${o.zona?'<path d="M95 40L330 30L370 180L300 268L120 250Z" fill="#2563eb22" stroke="#2563eb" stroke-width="2"/>':''}${ruta?`<path d="${ruta}" stroke="#2563eb" stroke-width="4.5" fill="none" stroke-linejoin="round" vector-effect="non-scaling-stroke"/>`:''}</svg>${px.map(([x,y,c,t,a])=>`<${a?'button':'span'} class="pin" style="left:${x}%;top:${y}%;background:${c}"${a?act(a)+` aria-label="Ver en el mapa"`:''}>${IC[t]?ic(t):h(t)}</${a?'button':'span'}>`).join('')}<span class="at">OpenStreetMap contributors</span></div>`;
