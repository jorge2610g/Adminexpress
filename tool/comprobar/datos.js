exports.base=({h,d,iq,tr,rows})=>{const f=n=>new Date(Date.now()+n*864e5).toISOString();
const D=(i,n,ap,now,x={})=>({user_id:'d'+i,full_name:n,email:'ejemplo'+i+'@correo.com',phone:'+56 9 5550 010'+i,approval_status:ap,online_status:now?'online':'offline',account_status:'active',active_mode:'driver',rating:4.9-i*.1,completed_trips:i*9,created_at:d(i*4),location_updated_at:h(i/3),vehicle_type:i%3?'motorcycle':'car',vehicle:'Honda CB'+i+'0',color:'Rojo',plate:'ABC'+i+'2',now_state:now,services:['ride','parcel'].slice(0,1+i%2),plan:i%2?'Plan Semanal':null,plan_expires_at:i%2?f(i):null,balance:i%4?i*1200:-8500,debt_total:i%4?0:8500,debt_limit:5000,push_active:i!==5,suspended_until:null,docs_pending:0,docs_rejected:0,issues:[],...x});
const all=[D(6,'Fabián Godoy Contreras','pending','',{issues:['por_revisar'],completed_trips:0,docs_pending:2}),D(1,'Julio Araya','approved','libre'),D(2,'Marta Rojas','approved','viaje'),D(3,'Pedro Soto Valenzuela','approved','local'),D(4,'Iván Lagos','approved','',{issues:['documento','deuda','sin_avisos']}),D(5,'Rosa Díaz','approved','envio',{issues:['sin_avisos']}),D(7,'Nadia Pérez','pending','',{issues:['sin_documentos'],completed_trips:0,vehicle:null,plate:null}),D(8,'Óscar Leiva','suspended',''),D(9,'Luis Mena','rejected','')];
const T={todos:()=>1,conectados:c=>c.now_state,por_aprobar:c=>c.approval_status==='pending',problema:c=>c.approval_status==='approved'&&c.issues.length,activos:c=>c.approval_status==='approved',suspendidos:c=>c.approval_status==='suspended',rechazados:c=>c.approval_status==='rejected',modo_pasajero:()=>0};
const sv=(i,s,st,x={})=>({id:'v'+i,kind:'ride',service:s,state:st,created_at:h(i*5),completed_at:h(i*5),origin:s==='rest'?'Pizzería Demo':'Playa Cavancha',destination:'Los Molles 2310',total:3200+i*400,currency:'CLP',...x});
const hoy=[sv(1,'viaje','fin'),sv(2,'rest','fin'),sv(3,'envio','canc'),sv(4,'viaje','fin')];
const lvl=c=>({level:'pro',window_days:30,metrics:{trips:c.completed_trips,rating:c.rating,response_rate:72.4,cancel_rate:6.1},thresholds:{elite:{trips:30}}});
const find=id=>all.find(c=>c.user_id===id)||all[0];
const mov=[{id:1,type:'topup',amount:5000,created_at:h(3)},{id:2,type:'payment',amount:-1500,created_at:h(20)}];
const rq=[{id:'q1',request_kind:'service',driver_id:'d2',driver_name:'Marta Rojas',driver_phone:'+56 9 5550 0102',service_key:'parcel',city:'Iquique',status:'pending',created_at:h(5)},{id:'q2',request_kind:'phone',driver_id:'d1',driver_name:'Julio Araya',old_value:'+56 9 5550 0101',new_value:'+56 9 5550 0141',status:'pending',created_at:h(2)}];
// Alertas
const em=[{id:'x',user_name:'Carla Núñez',status:'open',created_at:h(.03),latitude:-20.2307,longitude:-70.1357}];
const fl=(i,n,st,x)=>({id:'f'+i,trip_id:'t'+i,severity:i===2?'medium':'high',reasons:[x.r],metrics:{minutos_reales:x.m[0],minutos_estimados:x.m[1],km_recorridos:x.k[0],km_ruta:x.k[1],metros_fin_vs_destino:x.f},review_status:st,review_note:null,created_at:h(i*9),completed_at:h(i*9),driver_id:'d'+x.d,driver_name:n,passenger_name:'Camila Vera',service_key:'moto',pickup:x.p[0],destination:x.p[1],fare:x.t,currency:'CLP',open_flags_driver:1});
const flags=[fl(1,'Iván Lagos','open',{r:'fin_lejos_del_destino',m:[3,11],k:[.8,4.2],f:3100,d:4,p:['Sotomayor 620','Playa Brava'],t:2900}),fl(2,'Mario Peña','open',{r:'misma_pareja_repetida',m:[4,5],k:[1.1,1.2],f:40,d:9,p:['Vivar 900','Orella 505'],t:1500}),fl(3,'Rosa Díaz','cleared',{r:'termino_antes_de_lo_previsto',m:[6,9],k:[2.4,3],f:200,d:5,p:['Zofri','Bolívar 390'],t:2700})];
// Restaurantes y Súper
const loc=(id,name,cat,open,rating,mode)=>({id,name,category_key:cat,open_override:open,rating,courier_mode:mode,zone_id:iq,active:true,preview_visible:true,production_visible:true,business_hours:{mon:[{from:'11:00',to:'23:00'}],tue:[{from:'11:00',to:'23:00'}],sat:[{from:'12:00',to:'00:00'}]}});
const locs=[loc('m1','Pizzería Demo','restaurants',true,4.7,'both'),loc('m2','Sushi Demo','restaurants',true,4.5,'menu'),loc('m3','Café Demo','restaurants',false,0,'courier'),loc('m4','Minimarket Demo','markets',true,4.6,'both')];
const prod=(i,n,p,f,img)=>({id:'p'+i,name:n,price:p,currency_code:'CLP',active:true,is_featured:f,image_url:img});
return{admin_emergencies_list_v1:()=>em,
 admin_services_list_v1:()=>rows.map(r=>r.merchant_name==='Pizzería Demo'?{...r,merchant_id:'m1'}:r),
 admin_feature_switch_scopes_v1:()=>({rules:[{switch_key:'marketplace_courier_live_map_enabled',environment:'production',enabled:true}],zones:[{id:iq,name:'Iquique',country_code:'CL'}],log:[]}),
 admin_marketplace_state_scoped:()=>({settings:{preview_enabled:true,production_enabled:true},merchants:locs,categories:['Pizza','Sushi','Hamburguesas'].map((n,i)=>({id:'c'+i,name:n,category_key:n.toLowerCase(),active:true,preview_visible:true,production_visible:true})),banners:[{id:'b1',title:'Pizza de la semana',merchant_id:'m1',merchant_category_key:'restaurants',active:true,preview_visible:true,production_visible:true}]}),
 admin_marketplace_list_home_sections:()=>[{id:'s1',zone_id:iq,title:'Más pedidos',sort_order:1,active:true,preview_visible:true,production_visible:true},{id:'s2',zone_id:iq,title:'Con descuentos',sort_order:2,active:true,preview_visible:true,production_visible:true}],
 admin_marketplace_v2_state:()=>({home_sections:[]}),admin_marketplace_merchant_applications:()=>[],
 admin_delivery_dashboard:()=>({currency:'CLP',orders:{total:29,delivered:25,cancelled:1,active:3,sales:203000,average_ticket:8120,series:[],top_merchants:[{name:'Pizzería Demo',orders:14,sales:98000},{name:'Sushi Demo',orders:9,sales:61000},{name:'Minimarket Demo',orders:6,sales:44000}]},shipments:{total:4,series:[]},direct:{total:2},settlements:{by_status:[]}}),
 admin_marketplace_merchant_detail:b=>({merchant:locs.find(m=>m.id===b.p_merchant_id)||locs[0],products:[prod(1,'Pizza familiar',9900,true,'x'),prod(2,'Pizza mediana',7900,true,'x'),prod(3,'Empanada',1000,false,'')]}),
 admin_marketplace_merchant_commission_get:()=>({commission_percent:10,is_default:true}),
 admin_express_payouts_v1:()=>({mode:'merchant_pays'}),
 admin_marketplace_settlements_v1:()=>({currency:'CLP',can_review:true,cuts:[['k1','Pizzería Demo','under_review',48200],['k2','Sushi Demo','pending',21500],['k3','Pizzería Demo','paid',52100]].map(([id,n,st,a])=>({id,merchant_name:n,status:st,amount:a,commission:a,currency_code:'CLP',week_start:'2026-12-14',week_end:'2026-12-20',reference:st==='under_review'?'TRX-123':null,orders:[]})),open_week:[{merchant_name:'Pizzería Demo',amount:18600,orders:3}],payable:[]}),
 admin_settlement_account_get_v1:()=>({bank_name:'BancoEstado',account_type:'Cuenta corriente',account_number:'000123456'}),
 admin_marketplace_phase2_state:()=>({zones:[{zone_id:iq,zone_name:'Iquique',country_code:'CL',currency_code:'CLP',customer_base_fee:1000,customer_per_km:300,customer_min_fee:1900,driver_pickup_fee:700,driver_dropoff_fee:300,driver_per_km:250,driver_min_payout:1500,customer_service_fee:200}],plus_plans:[{id:'pl',zone_id:iq,zone_name:'Iquique',country_code:'CL',currency_code:'CLP',monthly_price:4990,free_delivery:true,default_discount_percent:5,active:true}],benefits:[],merchants:locs,recent_orders:[]}),
 admin_marketplace_list_service_categories:()=>[],
 admin_emergency_detail_v1:()=>({emergency:{id:'x',status:'open',created_at:h(.03),latitude:-20.2307,longitude:-70.1357,zone_name:'Iquique'},passenger:{id:'p1',name:'Carla Núñez',phone:'+56 9 5550 0220',email:'ejemplo@correo.com',account_status:'active'},driver:{name:'Julio Araya',phone:'+56 9 5550 0101',vehicle:'Honda CB125',plate:'PXKT-41',rating:4.8,account_status:'active',online_status:'online'},trip:{status:'emergency',category:'motorcycle',origin:'Ramírez 940',destination:'Zofri',final_fare:2500,currency:'CLP'}}),
 admin_trip_integrity_list:b=>flags.filter(f=>b.p_status==='all'||f.review_status===b.p_status),
 admin_driver_integrity_list:()=>[{driver_id:'d4',driver_name:'Iván Lagos',approval_status:'approved',cycle:1,warnings:2,suspended:false,suspended_until:null},{driver_id:'d9',driver_name:'Mario Peña',approval_status:'approved',cycle:3,warnings:3,suspended:true,suspended_until:d(-2)}],
 admin_moto_comfort_reports_v1:()=>[{driver_id:'d1',name:'Julio Araya',comfort_trips:34,strikes:1,blocked:false,suspended_until:null,mode:'comfort',reports:[{id:'r1',created_at:d(4),dismissed:false}]}],
 admin_trip_integrity_notifications:()=>[{id:'n1',driver_id:'d4',driver_name:'Iván Lagos',title:'Aviso por irregularidad',body:'Tu viaje terminó lejos del destino.',alert_kind:'trip_integrity_warning',trip_id:'t1',is_read:false,created_at:h(20)},{id:'n2',driver_id:'d9',driver_name:'Mario Peña',title:'Suspensión de 1 día',body:'',alert_kind:'trip_integrity_suspension',trip_id:null,is_read:true,created_at:d(6)}],
 admin_drivers_board_v1:b=>{const s=(b.p_search||'').toLowerCase(),x=all.filter(c=>(c.full_name+c.phone+(c.plate||'')).toLowerCase().includes(s));const sup=b.p_zone_id!==tr;return{currency_code:'CLP',money:sup,services_active:['ride','parcel'],counts:Object.fromEntries(Object.entries(T).map(([k,f])=>[k,x.filter(f).length])),rows:x.filter(T[b.p_tab||'todos'])}},
 admin_driver_detail_v2:b=>{const c=find(b.p_user_id);return{user:{full_name:c.full_name,email:c.email,phone:c.phone,account_status:'active',created_at:c.created_at},driver:{approval_status:c.approval_status,online_status:c.online_status,zone_id:iq,country_code:'CL',profile_photo_path:'x/profile/a.jpg'},vehicles:[{id:'v1',is_active:true,vehicle_type:c.vehicle_type,brand:'Honda',model:'CB190',color:'Rojo',plate:c.plate,year:2022,photo_paths:[]}],documents:[{id:'k1',document_type:'driver_license',status:c.approval_status==='pending'?'pending':'verified',front_object_path:'a/b',back_object_path:'a/c',review_parts:{front:{path:'a/b',status:'pending'},back:{path:'a/c',status:'approved'}}}],identity_verifications:[],rating_summary:{average:c.rating,count:12},subscription:{plan_name:c.plan||'',status:'active',expires_at:c.plan_expires_at,plan_id:1},recent_trips:[]}},
 admin_driver_summary_v1:b=>{const c=find(b.p_driver_id);return{row:c,services_active:['ride','parcel'],currency_code:'CLP',money:true,level:lvl(c),position:c.now_state?{latitude:-20.2307,longitude:-70.1357}:null,done:c.completed_trips,cancelled:2,services:hoy,earned:{day:14200,week:98400,month:312000},movements:mov,log:[{created_at:h(4),action:'set_driver_approval',actor:'Administrador Demo',details:{status:'approved'}},{created_at:h(9),action:'driver_kyc_photo_review',actor:'Sistema',details:{status:'approved',slot:'front'}},{created_at:h(30),action:'driver_profile_change_reject',actor:'Administrador Demo',details:{reason:'foto borrosa'}}]}},
 admin_driver_work_permission_list:()=>[{service_key:'ride',status:'approved'},{service_key:'parcel',status:'pending'}],
 admin_driver_requests_v1:b=>b.p_status==='history'?[{...rq[1],id:'q9',status:'rejected',reject_reason:'El número no es suyo',reviewed_at:h(1),reviewed_by_name:'Administrador Demo'},{...rq[0],id:'q8',status:'approved',reviewed_at:h(8),reviewed_by_name:'Administrador Demo'}]:rq,
 admin_document_review_overview_v1:b=>({counts:{pending:1},cases:[{id:'c1',kind:'driver_license',status:'pending',reasons:['number_mismatch'],blocks_online:true,is_blocking:true,min_confidence:.8,number_tail:'789',card_type:'new',account_code:'A1B2',created_at:h(1)}]}),
 admin_driver_review_people_v1:()=>({c1:{name:'Iván Lagos',driver_id:'d4'}}),
 admin_zone_list_scoped:()=>[{id:iq,name:'Iquique',city:'Iquique',country:'Chile',country_code:'CL',zone_key:'iquique',currency_code:'CLP'}],
 ...preciosDemo({h,iq,tr}),
 ...ciudadesDemo({iq,tr})}};
// Respuestas inventadas de «Servicios y precios».
const preciosDemo=({h,iq,tr})=>{
const sv=(k,n,v,m,o={})=>({id:'sv-'+k,service_key:k,name:n,description:'',icon_key:'local_taxi',vehicle_type:v,enabled:true,passenger_visible:true,driver_visible:true,allow_bidding:true,allow_fixed_price:true,scheduled_enabled:true,sort_order:10,price_mode:m,coming_soon:false,...o});
const services=[sv('motorcycle','Moto Express','motorcycle','both'),sv('economy','Express','car','both'),sv('comfort','Confort','car','offer'),sv('xl','XL','xl','both',{enabled:false,passenger_visible:false}),sv('parcel','Envíos','motorcycle','offer'),sv('parcel_moto','Envío · Moto','none','both',{passenger_visible:false})];
const f=(k,m,b,km,min,scope='zone_service')=>({id:'f-'+k+m,scope_type:scope,service_key:k,zone_id:scope==='zone_service'?iq:null,price_mode:m,base_fare:b,per_km:km,per_minute:0,minimum_fare:min,surge_multiplier:1,commission_percent:10,active:true});
return{
 admin_zone_service_list_env_v1:()=>services,
 admin_demand_summary_v1:()=>({days:30,total:412,normal:404,raised:0,lowered:8}),
 admin_fare_list:()=>[f('motorcycle','offer',1000,350,1200),f('motorcycle','fixed',1200,400,1400),f('economy','offer',1600,500,2200),f('economy','fixed',1900,550,2500),f('comfort','offer',2100,650,3000),f('xl','offer',2600,800,3800),f('parcel','offer',1100,350,1300),f('parcel_moto','fixed',1300,400,1500),f(null,'offer',1000,400,1200,'global')],
 admin_fare_rounding_get:()=>({increment:1,currency:'CLP'}),
 admin_distance_fare_steps_get:b=>({steps:[],currency:'CLP'}),
 admin_special_fare_list:()=>[{id:'l1',name:'Aeropuerto',zone_type:'airport',service_key:'*',price_mode:'*',fixed_fare:12000,per_km:400,priority:100,active:true,polygon:[{lat:-20.53,lng:-70.18},{lat:-20.54,lng:-70.17},{lat:-20.55,lng:-70.19}]}],
 admin_fare_time_rules_list:b=>({timezone:'America/Santiago',rules:b.p_service_key==='motorcycle'?[{id:'n1',name:'Tarifa nocturna',start_time:'22:00',end_time:'05:00',days_of_week:[1,2,3,4,5,6,7],base_fare:1500,per_km:450,per_minute:0,minimum_fare:1800,active:true,price_mode:'both'}]:[]}),
 admin_dynamic_pricing_qa_state_scoped:()=>({settings:{channel:'production',enabled:true,low_ratio:.5,low_multiplier:.9,low_min_drivers:2,radius_km:.75,window_minutes:5,min_requests:3,elevated_ratio:1.2,high_ratio:2,critical_ratio:3,elevated_multiplier:1.1,high_multiplier:1.2,critical_multiplier:1.35,max_multiplier:1.5},cities:[]}),
 admin_zone_cancellation_fee_get:()=>({enabled:true,passenger_fee:500,driver_fee:500,currency:'CLP'}),
 admin_driver_quick_offer_get:()=>({steps:[200,500,1000],currency:'CLP',configured:true}),
 admin_settings_get:()=>({currency:'CLP',dispatch_mode:'broadcast',search_timeout_seconds:180,search_radius_km:15,fixed_dispatch_seconds:30,offer_timeout_seconds:20,search_offer_visible_seconds:180,scheduled_rides_enabled:true,scheduled_reminder_minutes:10,share_trip_enabled:true,ratings_enabled:true,rating_comment_enabled:true,extra_moto_trips_max:3}),
 admin_feature_switch_scopes_v1:()=>({rules:[{switch_key:'call_normal_enabled',environment:'production',zone_id:iq,enabled:true}],zones:[{id:iq,name:'Iquique',country_code:'CL'},{id:tr,name:'Trinidad',country_code:'BO'}],log:[]}),
 };};
// Respuestas inventadas de «Ciudades».
const ciudadesDemo=({iq,tr})=>{
const z=(id,name,country,cc,cur,lat,lng,x)=>({id,zone_key:name.toLowerCase(),name,city:name,region_department:'',country,country_code:cc,currency_code:cur,active:true,center_latitude:lat,center_longitude:lng,radius_km:18,coverage_mode:'radius',driver_registration_enabled:true,country_active:true,passenger_landing_order:['ride','delivery','market'],...x});
const zones=[z(iq,'Iquique','Chile','CL','CLP',-20.23,-70.135),z(tr,'Trinidad','Bolivia','BO','BOB',-14.83,-64.9,{coverage_mode:'polygon',passenger_landing_order:['ride','delivery']})];
const poly=(lat,lng,d)=>[{lat:lat+d,lng:lng-d},{lat:lat+d,lng:lng+d},{lat:lat-d,lng:lng}];
return{
 admin_country_list:()=>[{country_code:'CL',name:'Chile',currency_code:'CLP',active:true},{country_code:'BO',name:'Bolivia',currency_code:'BOB',active:true}],
 admin_zone_list_for_country:b=>zones.filter(x=>x.country_code===b.p_country_code),
 admin_zone_coverage_get:b=>({coverage_mode:b.p_zone_id===tr?'polygon':'radius',polygon:b.p_zone_id===tr?poly(-14.83,-64.9,.05):null}),
 admin_zone_market_modules_v1:b=>b.p_zone_id===tr?[{module_key:'restaurants',state:'coming_soon'},{module_key:'markets',state:'coming_soon'}]:[],
 admin_payment_method_catalog_list:()=>[{provider_key:'cash',display_name:'Efectivo'},{provider_key:'mp',display_name:'Mercado Pago'},{provider_key:'qr',display_name:'QR Bolivia'}],
 admin_zone_payment_methods:b=>(b.p_zone_id===tr?['cash','qr']:['cash','mp']).map(k=>({provider_key:k,enabled:true})),
 admin_partner_list:b=>b.p_zone_id===iq?[{id:'p1',name:'Sindicato Demo',organization_type:'syndicate',status:'active',commission_percent:10,drivers_active:12}]:[],
 admin_security_zone_list:()=>[{id:'s1',zone_id:iq,name:'Sector nocturno',zone_type:'caution',applies_to:'both',severity:3,active:true,message:'Este sector requiere mayor precaución.',city:'Iquique',country:'Chile',polygon:poly(-20.23,-70.14,.012)}],
 admin_zone_service_bar_order_v1:()=>['ride','delivery','restaurants','markets'],
 admin_environment_allowed:()=>true,
};};

// Clientes.
{const prev=exports.base;exports.base=o=>{const{h,d,iq,tr}=o;
const C=(i,n,orders,rating,balance,push,st,last,x={})=>({user_id:'k'+i,full_name:n,email:'ejemplo'+i+'@correo.com',phone:'+56 9 5550 02'+String(i).padStart(2,'0'),account_status:st,created_at:d(20+i*9),orders,rating,rating_count:rating?8:0,balance,push_active:push,last_order_at:last,is_driver:false,...x});
const all=[C(1,'Camila Vera',12,5,0,true,'active',h(1)),C(2,'Andrés Muñoz',4,4.8,0,true,'active',h(2)),C(6,'Elena Fuentes',31,4.9,10000,true,'active',h(1)),C(15,'Diego Ruiz',3,4.2,-500,false,'active',h(26)),C(10,'Valeria Pinto',1,null,0,false,'active',h(3)),C(18,'Hugo Lara',0,null,0,false,'active',null),C(19,'Samuel Ortiz',7,3.1,0,true,'blocked',d(15))];
const T={todos:()=>1,frecuentes:c=>c.orders>=10,nuevos:c=>Date.now()-new Date(c.created_at)<30*864e5,sin_pedir:c=>!c.last_order_at,sin_avisos:c=>!c.push_active,con_deuda:c=>c.balance<0,por_activar:c=>c.account_status==='pending',suspendidos:c=>c.account_status==='suspended',bloqueados:c=>c.account_status==='blocked'};
const find=id=>all.find(c=>c.user_id===id)||all[0];
const sv=(i,s,st)=>({id:'w'+i,kind:s==='viaje'?'ride':s==='envio'?'delivery':'order',service:s,state:st,created_at:h(i*7),completed_at:h(i*7),origin:s==='rest'?'Pizzería Demo':'Playa Cavancha',destination:'Los Molles 2310',total:3200+i*400,currency:'CLP'});
return{...prev(o),
 admin_customers_board_v1:b=>{const s=(b.p_search||'').toLowerCase(),x=all.filter(c=>(c.full_name+c.phone).toLowerCase().includes(s));const money=b.p_zone_id!==tr;return{currency_code:'CLP',money,counts:Object.fromEntries(Object.entries(T).map(([k,f])=>[k,x.filter(f).length])),rows:x.filter(T[b.p_tab||'todos'])}},
 admin_customer_summary_v1:b=>{const c=find(b.p_user_id);return{currency_code:'CLP',money:true,by_service:{viaje:31,envio:11,rest:8,super:1},last_at:c.last_order_at,services:[sv(1,'viaje','fin'),sv(2,'rest','fin'),sv(3,'envio','canc')],push_active:c.push_active,balance:c.balance,spent_month:74400,coupons_used:1,movements:[{id:1,type:'topup',amount:10000,created_at:h(30)}]}},
 admin_user_detail_v2:b=>{const c=find(b.p_user_id);return{user:{full_name:c.full_name,email:c.email,phone:c.phone,account_status:c.account_status,active_mode:'passenger',last_zone_id:iq,created_at:c.created_at},zone:{id:iq},rating_summary:{average:c.rating,count:c.rating_count},wallet:{},recent_trips:[]}},
 admin_passenger_identity_get_v1:()=>({exists:true,status:'manual_review',read_full_name:'Elena Fuentes',similarity:.91,last_selfie_on:d(1),reasons:['face_mismatch']}),
 admin_passenger_verification_settings_get:()=>({profile_photo_required:true,identity_document_required:false,face_selfie_required:false})};};}

// Soporte.
{const prev=exports.base;exports.base=o=>{const{h}=o;const t=(i,n,role,msg,ago,u,user)=>({ticket_id:'t'+i,user_id:user,full_name:n,phone:'+56 9 5550 020'+i,role,status:'open',opened_at:h(ago+1),last_message:msg,last_message_at:h(ago),unread_count:u});
return{...prev(o),
 admin_support_tickets_v1:b=>({open_count:3,closed_count:14,tickets:b.p_status==='closed'?[]:[t(1,'Camila Vera','passenger','¿Dónde va mi pedido?',.2,2,'k1'),t(2,'Julio Araya','driver','No me llega el aviso',.7,0,'d1'),t(3,'Valeria Pinto','passenger','Cancelaron y no me devolvieron',.5,1,'k10')]}),
 admin_support_ticket_messages_v1:()=>({ticket:{},messages:[{sender_role:'user',body:'¿Dónde va mi pedido?',created_at:h(.2)},{sender_role:'admin',body:'Lo estamos revisando.',created_at:h(.1)}]})};};}

// Equipo.
{const prev=exports.base;exports.base=o=>{const{h,iq,tr}=o;
const cat=[];const P=(m,ready,...ks)=>ks.forEach(([k,label,sensitive])=>cat.push({key:m+'.'+k,module_key:m,group_label:m,label,sensitive:!!sensitive,ready}));
P('dashboard',true,['view','Ver dashboard'],['edit_social_links','Editar enlaces de redes sociales de la app']);
P('live_operations',true,['view','Ver operación en vivo']);
P('trips',true,['view','Ver viajes'],['cancel','Cancelar viajes'],['reassign','Reasignar conductor'],['release','Liberar viaje'],['start','Iniciar viaje'],['complete','Completar viaje']);
P('drivers',true,['view','Ver conductores'],['view_documents','Ver cédula, licencia y fotos del vehículo',1],['edit','Editar ficha del conductor'],['approve','Aprobar conductores'],['suspend','Suspender / marcar pendiente']);
P('users',true,['view','Ver usuarios'],['edit','Editar usuarios'],['suspend','Suspender / activar cuentas']);
P('safety_sos',true,['view','Ver seguridad y SOS'],['resolve','Resolver emergencias SOS']);
P('payments',true,['view','Ver pagos y billeteras'],['adjust_wallet','Ajustar saldo de billeteras',1],['withdrawals','Pagar o rechazar retiros',1]);
P('fares',true,['view','Ver tarifas'],['edit','Crear y editar tarifas']);
P('subscriptions',true,['view','Ver suscripciones'],['edit_plans','Crear y editar planes']);
P('notifications',true,['view','Ver notificaciones y avisos'],['send','Enviar avisos y notificaciones'],['support','Responder y cerrar conversaciones de soporte']);
P('reports',false,['view','Ver reportes']);
const A=(id,name,role,active,zone,perms)=>({user_id:id,full_name:name,email:'persona'+id+'@ejemplo.com',access_role:role,active,zone_id:zone===tr?tr:iq,zone_name:zone===tr?'Trinidad':'Iquique',country:zone===tr?'Bolivia':'Chile',allowed_modules:[...new Set(perms.map(k=>k.split('.')[0]))],allowed_permissions:perms});
return{...prev(o),
 admin_permission_catalog_v1:()=>cat,
 admin_panel_access_list:()=>[A('o1','Operador Demo','operator',true,tr,['dashboard.view','live_operations.view','drivers.view','trips.view','trips.cancel','users.view','notifications.view','notifications.send','notifications.support']),A('o2','Operadora Demo','operator',false,iq,['users.view']),A('s1','Administrador Demo','super_admin',true,iq,[])],
 admin_country_list_scoped:()=>[{country_code:'CL',country:'Chile'}],
 admin_user_list_v4:()=>[{user_id:'k1',full_name:'Camila Vera',email:'ejemplo1@correo.com',account_status:'active'}]};};}

// Reportes: cifras inventadas.
{const antes=exports.base;exports.base=x=>({...antes(x),
 admin_report_summary_v2:()=>({trips_total:640,trips_completed:520,trips_cancelled:96,delivery_total:191,delivery_completed:160,delivery_cancelled:22,paid_volume:0,new_users:104,emergencies:2}),
 admin_report_detail_v1:b=>{const tr=b.p_zone_id===x.tr,dias=Math.round((new Date(b.p_to)-new Date(b.p_from))/864e5),n=[58,63,81,94,72,61,87];
  return{currency:tr?'BOB':'CLP',total:516,completed:420,cancelled:78,amount:tr?18420.5:1284000,new_customers:87,
   by_day:Array.from({length:dias},(_,i)=>({day:new Date(+new Date(b.p_from)+i*864e5).toISOString().slice(0,10),total:n[i%7],completed:n[i%7]-9})),
   by_service:(tr?['viaje','envio']:['viaje','envio','rest','super']).map((s,i)=>({service:s,total:[325,96,64,31][i],completed:[260,80,55,25][i]})),
   why:[{reason:'sin_conductor',total:31},{reason:'cliente',total:22},{reason:'conductor',total:9},{reason:'local',total:6}]}},
 admin_audit_list_v2:b=>b.p_channel==='preview'?[{id:9,admin_user_id:'a1',admin_name:'Administrador Demo',action:'set_driver_approval',entity_type:'driver_profile',created_at:x.h(30),details:{}}]:[
  {id:1,admin_user_id:'a1',admin_name:'Administrador Demo',action:'set_driver_approval',entity_type:'driver_profile',created_at:x.h(1),details:{}},
  {id:2,admin_user_id:'op1',admin_name:'Operador Demo',action:'driver_profile_change_reject',entity_type:'driver_profile',created_at:x.h(3),details:{}},
  {id:3,admin_user_id:null,admin_name:null,action:'set_driver_approval',entity_type:'driver_profile',created_at:x.h(26),details:{source:'auto_approval'}}],
 admin_panel_access_list:()=>[{user_id:'op1',access_role:'operator'},{user_id:'a1',access_role:'super_admin'}]});}

// Avisos y tutoriales: datos inventados.
{const antes=exports.base;exports.base=x=>({...antes(x),
 admin_partner_list:()=>[{id:'p1',zone_id:x.iq,name:'Sindicato Demo',organization_type:'sindicato'}],
 admin_push_audience_estimate_v2:b=>b.p_audience==='passengers'?{recipients:1198,push_enabled:986,native_enabled:900,web_enabled:86}:{recipients:78,push_enabled:71,native_enabled:66,web_enabled:5},
 admin_announcement_list_v1:()=>[{id:'a1',category:'evento',title:'Fiesta de aniversario',body:'Te invitamos este sábado.',audience:'drivers',zone_name:'Iquique',status:'published',state:'visible',with_push:true,push_campaign_id:'c1',read_count:40,audience_size:78,created_at:x.h(30),expires_at:null}],
 admin_notification_campaign_list_scoped:()=>[{id:'c1',title:'Fiesta de aniversario',recipients_targeted:78,push_enabled_recipients:71,provider_accepted_users:69,opened_users:31,read_users:40,created_at:x.h(30)},{id:'c2',title:'Alta demanda en el centro',audience:'drivers',zone_name:'Iquique',recipients_targeted:78,push_enabled_recipients:71,provider_accepted_users:69,opened_users:31,read_users:0,created_at:x.h(50)}],
 admin_notification_schedule_list_v1:()=>[{id:'s1',label:'Almuerzo',title:'¿Ya almorzaste?',body:'Pide ahora',audience:'passengers',kind:'daily',time_of_day:'12:30',next_run_local:'2026-12-25 12:30',timezone:'America/Santiago',active:true,recent_runs:[]}],
 admin_live_meeting_get_v1:()=>({active:false}),
 admin_driver_tutorials_v1:()=>({zones:[{id:x.iq,name:'Iquique'}],tutorials:[{id:'t1',title:'Cómo recibir tu primer viaje',duration_seconds:160,views:41,completed:33,category:'primeros_pasos',sort_order:0,published:true,required:true,zone_ids:[]}]}),
 app_social_links_public_v1:()=>[],admin_app_social_links_list_v1:()=>[]});}

// App y pruebas: datos inventados.
{const antes=exports.base;exports.base=x=>({...antes(x),
 admin_feature_switch_scopes_v1:()=>({zones:[{id:x.iq,name:'Iquique'}],rows:[],log:[]}),
 admin_single_app_release_status:()=>({production_store_build:208,next_google_play_build:209,candidate:null,play_sync:{build_number:208,version_name:'1.6.19',available_to_all:true,observed_at:x.h(2)},production_verified_build_job_id:'b1'}),
 admin_build_list:()=>[{id:'b1',platform:'android',status:'ready',signing_mode:'production',artifact_type:'single-app-candidate-apk+aab',version_name:'1.6.19',build_number:208,aab_url:'https://ejemplo.com/a.aab'}],
 latest_app_release:()=>({version_name:'1.6.19',build_number:208}),
 admin_android_update_distributions:()=>[{build_job_id:'b1',channel:'production',is_current:true,is_critical:true}],
 admin_audit_sandbox_state:()=>({groups:[{id:'g1',name:'Prueba Iquique',active:true,members:[{user_id:'u1',role:'passenger',full_name:'Pasajero Demo',email:'pasajero@ejemplo.com',enabled:true},{user_id:'u2',role:'driver',full_name:'Conductor Demo',email:'conductor@ejemplo.com',enabled:true}]}],candidates:[]}),
 admin_audit_load_snapshot_v2:()=>({run:{id:'r1',status:'active',city:'Iquique',center_latitude:-20.2307,center_longitude:-70.1357,metrics:{seed_duration_ms:412}},drivers:[{latitude:-20.231,longitude:-70.136}],requests:[{pickup_latitude:-20.229,pickup_longitude:-70.134}]}),
 admin_dynamic_pricing_qa_state:()=>({cities:[]})});}
{const antes=exports.base;exports.base=x=>({...antes(x),admin_settings_get:()=>({maintenance_mode:false,maintenance_message:'Estamos actualizando Express. Vuelve en unos minutos.'})});}
