// uso: node run.js <salida> <ancho> <alto> <escenario> [toques: "texto|texto"...]
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),path=require('path');
const D=path.join(__dirname,'web');
const iq='c3fb9bfd-22b9-49e3-94fc-3b9f98fe5e89',tr='a6a6b163-77ee-454e-bc24-494748f6653d';
const now=Date.now(),h=n=>new Date(now-n*36e5).toISOString(),d=n=>h(24*n);
const S=(id,service,state,ago,x={})=>({id:'s'+id,ref:'A'+(100+id),service,kind:service==='viaje'?'ride':service==='envio'?'parcel':'order',state,created_at:h(ago),total:4500+id*300,currency:'CLP',origin:'Ramírez 940',destination:['Los Molles 2310','Playa Cavancha','Av. La Tirana 3100','Playa Brava 1880'][id%4],merchant_name:service==='rest'?'Pizzería Demo':service==='super'?'Minimarket Demo':'',driver_name:state==='busca'?'':['Pedro Soto','Marta Rojas','Julio Araya'][id%3],customer_name:'Camila Vera',alert:id<4&&state==='busca'?'Sin repartidor':'',can:[],...x});
const rows=[S(1,'rest','busca',.2),S(2,'viaje','asig',.3),S(3,'envio','curso',.5),S(4,'super','asig',.4),...Array.from({length:26},(_,i)=>S(10+i,['viaje','envio','rest','super'][i%4],i%7===3?'canc':'fin',(i%9)*1.1+.2))];
const extra=fs.existsSync(__dirname+'/datos.js')?require('./datos.js'):{};
const base={admin_environment_allowed:()=>true,
 admin_country_list_scoped:()=>[{country_code:'BO',country:'Bolivia'},{country_code:'CL',country:'Chile'}],
 admin_zone_list_for_country:b=>b.p_country_code==='BO'?[{id:tr,name:'Trinidad',city:'Trinidad',country:'Bolivia',country_code:'BO',currency_code:'BOB',active:true}]:[{id:iq,name:'Iquique',city:'Iquique',country:'Chile',country_code:'CL',currency_code:'CLP',active:true}],
 admin_services_list_v1:()=>rows,admin_zone_services_v1:b=>b.p_zone_id===tr?['viaje','envio']:['viaje','envio','rest','super'],
 admin_zone_market_modules_v1:()=>[{module_key:'restaurants',state:'hidden'}],
 admin_dashboard_state_v2:()=>({metrics:{drivers_online:4,drivers_total:9},drivers:[1,2,3,4].map(i=>({user_id:'d'+i,name:'Conductor '+i,online_status:'online'})),active_trips:[{id:'t1',driver_id:'d1'}],active_deliveries:[{id:'e1',courier_id:'d2'}],emergencies:[{id:'x'}],activity:[]}),
 admin_emergencies_list_v1:()=>[{id:'x',user_name:'Carla Núñez',status:'open',created_at:h(.1)}],
 admin_trip_integrity_list:()=>[{id:1},{id:2}],admin_document_review_overview_v1:()=>({counts:{pending:3},cases:[]}),
 admin_support_tickets_v1:()=>({open_count:2,closed_count:14,tickets:[{ticket_id:'1',full_name:'Camila Vera',last_sender_role:'user',last_message:'¿Dónde va mi pedido?',status:'open',role:'passenger',last_message_at:h(.4),unread_count:1},{ticket_id:'2',full_name:'Julio Araya',last_sender_role:'admin',last_message:'Listo',status:'open',role:'driver',last_message_at:h(2)}]}),
 admin_wallets_overview_v1:()=>({currency_code:'CLP',pending_withdrawals:{count:1,amount:15000},pending_topups:{count:2,amount:20000}}),...extra.base?.({h,d,iq,tr,rows})};
const acc={super:{allowed:true,role:'super_admin',runtime_environment:'production',allow_preview:true,allow_production:true,allowed_modules:['*'],allowed_permissions:['*']},
 operdin:{allowed:true,role:'operator',runtime_environment:'production',allow_production:true,zone_id:tr,zone_name:'Trinidad',country:'Bolivia',country_code:'BO',allowed_modules:['dashboard','payments','subscriptions'],allowed_permissions:['payments.view','payments.withdrawals','payments.settle_debt']},
 oper:{allowed:true,role:'operator',runtime_environment:'production',allow_production:true,zone_id:tr,zone_name:'Trinidad',country:'Bolivia',country_code:'BO',allowed_modules:['dashboard','live_operations','trips','drivers','users','safety_sos'],allowed_permissions:['drivers.view','drivers.review_documents','safety_sos.resolve']}};
(async()=>{const[,,out,w,a,rol='super',...taps]=process.argv;
 const srv=http.createServer((q,r)=>{let f=path.join(D,decodeURIComponent(q.url.split('?')[0]));if(f.endsWith('/'))f+='index.html';fs.readFile(f,(e,b)=>{r.writeHead(e?404:200,{'content-type':{'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.json':'application/json'}[path.extname(f)]||'application/octet-stream'});r.end(e?'':b)})}).listen(0);
 const b=await chromium.launch(),c=await b.newContext({viewport:{width:+w,height:+a},locale:'es-CL',timezoneId:'America/Santiago'}),p=await c.newPage(),mis=new Set();
 p.on('pageerror',e=>console.log('PAGEERR',e.message.slice(0,300)));p.on('console',m=>{const t=m.text();if(!/404|ERR_|GPU|WebGL/.test(t))console.log(m.type(),t.slice(0,400))});
 await c.route(u=>u.host!==`localhost:${srv.address().port}`,async r=>{const u=new URL(r.request().url());const H={'access-control-allow-origin':'*','access-control-allow-headers':'*'};if(r.request().method()==='OPTIONS')return r.fulfill({status:200,headers:H});const m=u.pathname.match(/rpc\/(\w+)/);if(!m)return /localhost/.test(u.host)?r.fulfill({status:200,headers:H,contentType:'application/json',body:'[]'}):r.abort();let q={};try{q=JSON.parse(r.request().postData()||'{}')}catch(_){}
  const f=m[1]==='admin_access_context'?()=>acc[rol]:base[m[1]];if(!f)mis.add(m[1]);await r.fulfill({status:200,headers:H,contentType:'application/json',body:JSON.stringify(f?f(q):[])})});
 await p.goto(`http://localhost:${srv.address().port}/`);await p.waitForTimeout(3500);
 const sem=()=>p.evaluate(()=>{const e=document.querySelector('flt-semantics-placeholder');if(e)e.click()});await sem();await p.waitForTimeout(700);let n=0;
 for(const t of taps){if(t==='#'){await p.screenshot({path:`${out}_${++n}.png`});continue}
  if(t.startsWith('@')){const[x,y]=t.slice(1).split(',').map(Number);await p.mouse.click(x,y);await p.waitForTimeout(900);continue}
  if(t.startsWith('~')){await p.mouse.move(w/2,a/2);await p.mouse.wheel(0,+t.slice(1));await p.waitForTimeout(600);continue}
  const box=await p.evaluate(t=>{const x=[...document.querySelectorAll('flt-semantics,[aria-label]')].filter(e=>(e.getAttribute('aria-label')||e.textContent||'').trim().split('\n')[0]===t||(e.getAttribute('aria-label')||'').startsWith(t)).map(e=>e.getBoundingClientRect()).filter(r=>r.width&&r.height).sort((a,b)=>a.width*a.height-b.width*b.height)[0];return x&&[x.x+x.width/2,x.y+x.height/2]},t);
  if(!box){console.log('NO ESTÁ:',t);continue}await p.mouse.click(...box);await p.waitForTimeout(1200)}
 await p.screenshot({path:`${out}.png`});if(mis.size)console.log('sin datos:',[...mis].join(' '));await b.close();srv.close()})()
