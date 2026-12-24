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
 admin_passenger_verification_settings_get:()=>({profile_photo_required:true,identity_document_required:false,face_selfie_required:false}),
 admin_feature_switch_scopes_v1:()=>({rules:[],zones:[{id:iq,name:'Iquique',country_code:'CL'}],log:[]})};};}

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
