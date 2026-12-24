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
 admin_zone_list_scoped:()=>[{id:iq,name:'Iquique',city:'Iquique',country:'Chile',country_code:'CL',zone_key:'iquique',currency_code:'CLP'}]}};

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
