exports.base=({h,d,iq,tr})=>{const f=n=>new Date(Date.now()+n*864e5).toISOString();
const D=(i,n,ap,now,x={})=>({user_id:'d'+i,full_name:n,email:'ejemplo'+i+'@correo.com',phone:'+56 9 5550 010'+i,approval_status:ap,online_status:now?'online':'offline',account_status:'active',active_mode:'driver',rating:4.9-i*.1,completed_trips:i*9,created_at:d(i*4),location_updated_at:h(i/3),vehicle_type:i%3?'motorcycle':'car',vehicle:'Honda CB'+i+'0',color:'Rojo',plate:'ABC'+i+'2',now_state:now,services:['ride','parcel'].slice(0,1+i%2),plan:i%2?'Plan Semanal':null,plan_expires_at:i%2?f(i):null,balance:i%4?i*1200:-8500,debt_total:i%4?0:8500,debt_limit:5000,push_active:i!==5,suspended_until:null,docs_pending:0,docs_rejected:0,issues:[],...x});
const all=[D(6,'Fabián Godoy Contreras','pending','',{issues:['por_revisar'],completed_trips:0,docs_pending:2}),D(1,'Julio Araya','approved','libre'),D(2,'Marta Rojas','approved','viaje'),D(3,'Pedro Soto Valenzuela','approved','local'),D(4,'Iván Lagos','approved','',{issues:['documento','deuda','sin_avisos']}),D(5,'Rosa Díaz','approved','envio',{issues:['sin_avisos']}),D(7,'Nadia Pérez','pending','',{issues:['sin_documentos'],completed_trips:0,vehicle:null,plate:null}),D(8,'Óscar Leiva','suspended',''),D(9,'Luis Mena','rejected','')];
const T={todos:()=>1,conectados:c=>c.now_state,por_aprobar:c=>c.approval_status==='pending',problema:c=>c.approval_status==='approved'&&c.issues.length,activos:c=>c.approval_status==='approved',suspendidos:c=>c.approval_status==='suspended',rechazados:c=>c.approval_status==='rejected',modo_pasajero:()=>0};
const sv=(i,s,st,x={})=>({id:'v'+i,kind:'ride',service:s,state:st,created_at:h(i*5),completed_at:h(i*5),origin:s==='rest'?'Pizzería Demo':'Playa Cavancha',destination:'Los Molles 2310',total:3200+i*400,currency:'CLP',...x});
const hoy=[sv(1,'viaje','fin'),sv(2,'rest','fin'),sv(3,'envio','canc'),sv(4,'viaje','fin')];
const lvl=c=>({level:'pro',window_days:30,metrics:{trips:c.completed_trips,rating:c.rating,response_rate:72.4,cancel_rate:6.1},thresholds:{elite:{trips:30}}});
const find=id=>all.find(c=>c.user_id===id)||all[0];
const mov=[{id:1,type:'topup',amount:5000,created_at:h(3)},{id:2,type:'payment',amount:-1500,created_at:h(20)}];
const rq=[{id:'q1',request_kind:'service',driver_id:'d2',driver_name:'Marta Rojas',driver_phone:'+56 9 5550 0102',service_key:'parcel',city:'Iquique',status:'pending',created_at:h(5)},{id:'q2',request_kind:'phone',driver_id:'d1',driver_name:'Julio Araya',old_value:'+56 9 5550 0101',new_value:'+56 9 5550 0141',status:'pending',created_at:h(2)}];
return{admin_drivers_board_v1:b=>{const s=(b.p_search||'').toLowerCase(),x=all.filter(c=>(c.full_name+c.phone+(c.plate||'')).toLowerCase().includes(s));const sup=b.p_zone_id!==tr;return{currency_code:'CLP',money:sup,services_active:['ride','parcel'],counts:Object.fromEntries(Object.entries(T).map(([k,f])=>[k,x.filter(f).length])),rows:x.filter(T[b.p_tab||'todos'])}},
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
 admin_marketplace_state_scoped:()=>({settings:{production_enabled:true},merchants:[{active:true,production_visible:true}]}),
 admin_environment_allowed:()=>true,
};};
