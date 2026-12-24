// PROPUESTA: la Configuración ordenada. Cada función vive en su módulo y se quita lo que no hace nada.
// Los estados son los reales del 24/12/2026: [Iquique, Trinidad, Prueba].
G('Q','Propuesta: Configuración ordenada',true);
const FU={
msj:['Mensajes automáticos del viaje','Avisos que el sistema escribe solo en el chat: «tu conductor va en camino», «llegó».',[1,1,1]],
llI:['Llamada gratis por internet','Aparece en la ventana Llamar, en viajes y envíos.',[1,1,1]],
llN:['Llamada normal','Abre el teléfono con el número de la otra persona. Apagada, el número no se entrega.',[0,0,0]],
llW:['Mensaje por WhatsApp','Aparece en la ventana Llamar. Si las tres están apagadas, el botón Llamar desaparece.',[1,1,1]],
mult:['Varios mototaxis a la vez','Un pasajero con un viaje activo puede pedir otro, pagando con QR.',[0,0,1]],
progF:['Programados con precio fijo','El viaje sale solo al conductor más cercano unos minutos antes. Apagado, va con ofertas.',[0,0,1]],
flot:['Tarjeta flotante de ofertas','La oferta aparece sobre otras apps y con la pantalla bloqueada.',[1,1,1]],
nav:['Navegación dentro de la app','Botón «Navegar» con voz y ruta. Apagado, solo queda Waze.',[1,1,1]],
zona:['Desconectar fuera de la zona','El conductor que sale de la cobertura no puede quedar en línea.',[1,1,1]],
tel:['Probar mi teléfono','Botón para que el conductor compruebe que le llega y le suena un aviso.',[0,0,1]],
lee:['Leer carnés y licencias','El sistema lee la foto que sube el conductor y anota si algo no coincide.',[0,1,1]],
dup:['Frenar carnés repetidos','Si el número ya está en otra cuenta, no puede conectarse hasta que lo resuelvas.',[0,0,0]],
wa:['WhatsApp en cuentas nuevas','Quien se registra confirma su número con un código por WhatsApp.',[1,1,0]],
waT:['WhatsApp a todas las cuentas','También se lo pide a quienes ya estaban registrados.',[0,0,0]],
selfie:['Selfie al pedir viaje','En el primer viaje comprueba que es una persona real. Nunca lo bloquea.',[1,0,0]],
cLis:['Lista de cupones disponibles','El pasajero ve los cupones que puede usar.',[1,1,1]],
cSec:['Ofrecer a un conductor a la vez','El viaje con cupón se ofrece de uno en uno, no a todos.',[1,1,1]],
cHor:['Respetar el horario del cupón','Apagado, el cupón sirve a cualquier hora.',[1,1,1]],
cReg:['Cupones de regalo en tanda','Permite generar muchos códigos para imprimir o repartir.',[0,0,1]],
bSal:['Exigir saldo suficiente','No deja pedir con billetera si no alcanza.',[0,1,1]],
bMix:['Pago mixto','Paga una parte con billetera y el resto en efectivo o QR.',[0,0,1]],
bFij:['Billetera con precio fijo','Los viajes con billetera no pasan por ofertas.',[0,0,1]],
ret:['Retiro de saldo del conductor','El conductor puede pedir su dinero. Mínimos y comisión están en Retiros.',[0,1,1]],
llu:['Cobrar adicional por lluvia','Suma al precio cuando está lloviendo. Es todo para el conductor.',[0,0,0]],
mapa:['Mapa en vivo del repartidor','El local ve por dónde va su pedido.',[0,0,1]],
camb:['El local puede cambiar el pago','De transferencia a efectivo, o al revés, antes del retiro.',[0,0,1]],
cerca:['Recoger y entregar solo cerca','El repartidor debe estar a menos de 200 m. Vale para restaurante, súper y envíos.',[0,0,0]],
tut:['Videos obligatorios','Quien nunca completó un servicio debe verlos para poder conectarse.',[0,1,1]],
luz:['Lluvia simulada en Iquique','Para ver el aviso y el cobro sin esperar a que llueva.',[0,0,0]],
sim:['Conductores de demostración en movimiento','Se mueven solos en el mapa.',[1,1,1]],
vec:['Mapa del conductor de prueba (web)','Muestra cuánto tarda en cargar.',[1,1,1]],
cara:['Botón «Probar verificación facial»','Compara selfie y carné. Solo mide, no decide nada.',[0,0,1]]};
const zAc=()=>S.zona||ZONA;
const lug=()=>S.amb==='Prueba'?'Prueba':zAc()+' · Producción';
const fuK=(k,i)=>'fu·'+k+'·'+i;
const fuI=()=>S.amb==='Prueba'?2:zAc()==='Trinidad'?1:0;
const fuV=(k,i)=>S.v[fuK(k,i)]??!!FU[k][2][i];
// Una función: qué hace, si está encendida aquí, y «Dónde» para las demás ciudades.
const Fu=(k,extra='')=>{const[t,s]=FU[k],v=fuV(k,fuI());return`<div class="tg w" style="align-items:flex-start"><span>${h(t)}<small>${h(s)}</small><span class="wr" style="margin-top:6px;gap:4px">${chip(v?'Encendido aquí':'Apagado aquí',v?VE:GR)}${b('t s|location_on_outlined|Otras ciudades|dg:donde:'+k)}</span></span><button class="sw ${v?'on':''}" role="switch" aria-checked="${v}" aria-label="${h(t)}"${act('t:'+fuK(k,fuI())+':'+FU[k][2][fuI()])}></button></div>${extra}`};
D('donde',k=>({t:FU[k][0],s:'Dónde está encendido',w:460,b:['Iquique · Producción','Trinidad · Producción','Cuentas de Prueba'].map((l,i)=>{const v=fuV(k,i);return`<div class="tg w"><span>${l}<small>${v?'Encendido':'Apagado'}</small></span><button class="sw ${v?'on':''}" role="switch" aria-checked="${v}" aria-label="${l}"${act('t:'+fuK(k,i)+':'+FU[k][2][i])}></button></div>`}).join('')+`<p class="sub">Las apps lo notan en segundos.</p>`,a:['f||Listo|cl']}));
const aqui=()=>nota(`Los interruptores cambian solo ${lug()}.`,'','location_on_outlined');
const gr=(t,s,...ks)=>card(tit(t,s)+ks.map(k=>FU[k]?Fu(k):k).join(''));
const GUA=(t='Cambios guardados.')=>'<div style="height:12px"></div>'+b('f|save_outlined|Guardar|ok:'+t);
const todas=nota('Estos números valen para todas las ciudades y para Prueba.','gr','public_rounded');
// Un módulo que ya existe, con pestañas nuevas arriba. La primera es la pantalla de hoy.
const conTab=(cod,ts,fs3)=>()=>{const t=gv('cfg',ts[0][0]),i=ts.findIndex(x=>x[0]===t),cab=tabs('cfg',ts);return i===0?PAN[cod].fn().replace('<div class="pag">',`<div class="pag">${cab}`):pag(cab,...fs3[i-1]())};
const Q=(c,n,sc,cod,ts,fs3)=>P(c,n,sc,conTab(cod,ts,fs3),{pre:()=>{S.v[c+'·cfg']=ts[1][0]}});

P('Q1','Configuración, ya ordenada','Configuración',()=>pag(ph('Configuración','Solo queda lo que afecta a toda la app. Lo demás está en su módulo.'),
 card(tit('Modo mantenimiento','Bloquea la app a todos mientras arreglas algo.',chip(on('Modo mantenimiento')?'App bloqueada':'Operación normal',on('Modo mantenimiento')?RO:VE))+Tg('Modo mantenimiento','Úsalo solo en una emergencia.')+F('Mensaje que verán','Estamos actualizando Express. Vuelve en unos minutos.',{r:2})+GUA()),
 card(tit('¿Dónde está cada ajuste?','Toca uno para ir.')+g(2,[['tune_rounded|Reglas de viajes|Q2','Búsqueda, ofertas, programados, llamadas'],['how_to_reg_rounded|Solicitudes de conductores|Q4','Documentos por revisar y aprobación automática'],['drive_eta_rounded|Conductores|Q5','Tarjeta flotante, navegación, prueba de teléfono'],['people_rounded|Clientes|Q6','WhatsApp y selfie'],['storefront_rounded|Restaurantes y Delivery|Q7','Mapa en vivo, pago del local, entregar cerca'],['card_giftcard_outlined|Beneficios Express|Q8','Reglas de los cupones'],['account_balance_wallet_outlined|Billeteras|Q9','Saldo, pago mixto y retiros'],['payments_outlined|Tarifas|Q10','Adicional por lluvia'],['school_rounded|Tutoriales|Q11','Videos obligatorios'],['link_rounded|Enlaces y redes|Q12','TikTok, Facebook, Instagram y QR de descarga'],['science_rounded|Cuentas de prueba|Q13','Herramientas de prueba']].map(([x,s])=>{const[i,t,q]=x.split('|');return li(i,t,s,ic('chevron_right',20,GR),'salta:'+q)}))),
 card(tit('Últimos cambios','Quién encendió o apagó cada función.')+[['Videos obligatorios','Encendido · Trinidad','12/12 12:02'],['Retiro de saldo del conductor','Encendido · Trinidad','12/12 11:57'],['Aprobación automática','Encendido · Trinidad','08/12 10:12']].map(([t,s,f])=>li('history_rounded',t,s,`<small class="sub">${f}</small>`)).join(''))));

const TR=[['Búsqueda y ofertas','radar_rounded'],['Programados','event_outlined'],['Durante el viaje','route_rounded']];
P('Q2','Reglas de viajes','Reglas de viajes',()=>{const t=gv('t',TR[0][0]),pc=gv('Cómo se reparte un viaje con ofertas','A todos los conductores cercanos')!=='A todos los conductores cercanos';const X={
 'Búsqueda y ofertas':()=>todas+card(tit('Buscar conductor')+fs(F('Búsqueda · seg','180',{h:'Tiempo máximo. Después se le avisa al pasajero que no hubo conductor.'}),F('Distancia · km','15',{h:'Al conductor más lejano. Más allá no le llega la solicitud.'}),Se('Cómo se reparte un viaje con ofertas',['A todos los conductores cercanos','Primero los más cercanos'],0,{w:1,h:pc?'Empieza cerca y va ampliando si nadie oferta.':'Les llega a todos a la vez.'}),pc?F('Empieza a · km','1'):'',pc?F('Amplía cada vez · km','1'):''))
  +card(tit('Precio fijo','Se ofrece a un conductor a la vez.')+F('Segundos para aceptar','30',{h:'Entre 10 y 120. Si no acepta, pasa al siguiente.'}))
  +card(tit('Con ofertas')+fs(F('Solicitud · seg','180',{h:'Cuánto la ve el conductor.'}),F('Oferta · seg','20',{h:'Cuánto dura la del conductor.'}),F('Solicitudes','20',{h:'Cuántas ve a la vez.'}),F('Oferta mínima','1'),F('Oferta máxima','9999',{h:'En Chile no se aplica: los pesos son más altos.'}))+GUA()),
 Programados:()=>card(tit('Viajes programados')+Tg('Permitir viajes programados','Todas las ciudades.',1)+F('Avisar a conductores · minutos antes','10')+GUA())+aqui()+gr('Precio','','progF'),
 'Durante el viaje':()=>aqui()+gr('Contacto','Lo que aparece en la ventana Llamar.','llI','llN','llW')+gr('Viaje','','msj','mult',F('Viajes a la vez por pasajero','3',{h:'Entre 2 y 5. Vale para todas las ciudades.'}))+card(tit('Todas las ciudades')+Tg('Compartir viaje','Enlace para que un familiar siga el viaje.',1)+Tg('Calificaciones','Estrellas al terminar.',1)+Tg('Comentario en la calificación','',1)+GUA())};
 return pag(ph('Reglas de viajes','Cómo se busca conductor y qué pasa durante el viaje.'),tabs('t',TR),X[t]())});
P('Q3','Reglas de viajes · durante el viaje','Reglas de viajes',null,{base:'Q2',pre:()=>S.v['Q2·t']='Durante el viaje'});

const CAS=[['Marco Suárez','Cédula','El nombre leído no coincide con el de la cuenta','20/12 13:31'],['Rubén Melgar','Cédula','El nombre leído no coincide con el de la cuenta','19/12 15:33'],['Hugo Chávez','Licencia','El número leído no coincide con el escrito','19/12 11:53'],['Dayana Roca','Cédula','No se pudo leer la foto','18/12 20:15']];
Q('Q4','Conductores · documentos y aprobación','Solicitudes de conductores','B21',[['Solicitudes','how_to_reg_rounded'],['Por revisar','fact_check_outlined'],['Aprobación automática','verified_user_outlined']],[
 ()=>[ph('Documentos por revisar','El sistema tuvo dudas. Lo demás ya se aprobó solo.'),card(pl('dr',['Pendientes','Aprobados','Rechazados'])+'<div style="height:10px"></div>'+lleno(CAS.map(([n,d,m,f])=>`<div class="sec" style="margin-top:10px"><b>${n}</b><p class="sub">${d} · ${f}<br>${m}</p><div style="height:10px"></div>${bs('f s|check_rounded|Está bien|dg:docA','o s|open_in_new|Ver ficha|ir:Conductores','ro s||Rechazar|dg:docR')}</div>`).join(''),'No hay documentos por revisar.')),nota('Mientras está aquí, el conductor puede seguir trabajando.','gr')],
 ()=>[ph('Aprobación automática','Didit lee el carné y Luxand compara la cara.'),aqui(),
  card(Se('Qué hace el sistema con un conductor nuevo',['Lo aprueba si todo coincide','Solo anota lo que haría','Nada: lo aprueba una persona'],S.amb==='Prueba'||zAc()==='Trinidad'?0:'Nada: lo aprueba una persona',{h:'Con cualquier duda lo deja en «Por revisar». Nunca rechaza solo.'})+Fu('lee')+Se('Quién lee el carné',['Didit','Gemini'],0,{h:'Si Didit falla, lee Gemini.'})+Fu('dup')),
  g(4,[sm('Aprobados solos',10,'verified_rounded',VE),sm('Enviados a revisar',3,'fact_check_outlined',AM),sm('Se pidió otra foto',3,'photo_camera_rounded'),sm('Se pidió otro documento',3,'badge_outlined')],'f2'),
  card(tit('Últimas decisiones')+[['Marco Suárez','Aprobado automáticamente','20/12'],['Rubén Melgar','Se le pidió otra foto de perfil','19/12'],['Hugo Chávez','Se le pidió subir de nuevo su documento','23/12']].map(([n,s,f])=>li('person_outline_rounded',n,s,`<small class="sub">${f}</small>`)).join(''))]]);
Q('Q5','Conductores · app del conductor','Conductores','B18',[['Conductores','drive_eta_rounded'],['App del conductor','phone_iphone_rounded']],[
 ()=>[ph('App del conductor','Lo que el conductor tiene en su teléfono.'),aqui(),gr('Funciones','','flot','nav','zona'),gr('Prueba de teléfono','Máximo 1 cada 30 segundos y 10 al día.','tel',`<div style="height:10px"></div>`+g(3,[sm('Le sonó',3),sm('Con problema',1),sm('Sin respuesta',1)],'f2')+li('phone_iphone_rounded','Julio Araya','Le llegó y sonó','<small class="sub">07/12 18:14</small>'))]]);
Q('Q6','Clientes · registro y verificación','Clientes','B22',[['Clientes','people_rounded'],['Registro y verificación','verified_user_outlined']],[
 ()=>[ph('Registro y verificación','Qué se le pide a quien usa la app.'),aqui(),gr('Teléfono','Vale para pasajeros y conductores.','wa','waT'),gr('Identidad del pasajero','','selfie')]]);
Q('Q7','Restaurantes · reglas de pedidos','Restaurantes y Delivery','C1',[['Módulo','storefront_rounded'],['Reglas de pedidos','tune_rounded']],[
 ()=>[ph('Reglas de pedidos','Restaurante, súper y envíos.'),aqui(),gr('El local','','mapa','camb'),gr('El repartidor','','cerca')]]);
Q('Q8','Beneficios · reglas de cupones','Beneficios Express','D5',[['Beneficios','card_giftcard_outlined'],['Reglas','tune_rounded']],[
 ()=>[ph('Reglas de los cupones','Cómo se muestran y se reparten.'),aqui(),gr('Cupones','','cLis','cSec','cHor','cReg')]]);
Q('Q9','Billeteras · reglas','Billeteras','E2',[['Billeteras','account_balance_wallet_outlined'],['Reglas','tune_rounded']],[
 ()=>[ph('Reglas de la billetera','Cómo paga el pasajero y cómo cobra el conductor.'),aqui(),gr('Pasajero','','bSal','bMix','bFij'),gr('Conductor','','ret'),card(li('payments_outlined','Métodos de pago','Efectivo, QR, Mercado Pago… se eligen por ciudad en Pagos / Billetera.',ic('chevron_right',20,GR),'ir:Pagos / Billetera'))]]);
Q('Q10','Tarifas · lluvia','Tarifas','E6',[['Tarifas','payments_outlined'],['Lluvia','beach_access_outlined']],[
 ()=>[ph('Adicional por lluvia','Por ahora solo mide el clima de Trinidad.'),zAc()==='Trinidad'?aqui()+card(tit('Clima ahora','Fuente MET Norway · hace 8 min',chip('Sin lluvia',GR))+ig([['Última hora','0 mm'],['Próximas 2 horas','Sin lluvia'],['Adicional','Bs 0,50 por km'],['Tope','Bs 5']]))+gr('Cobro','','llu'):vac('Iquique no tiene adicional por lluvia.','beach_access_outlined')]]);
Q('Q11','Tutoriales · videos obligatorios','Tutoriales','G6',[['Tutoriales','school_rounded'],['Reglas','tune_rounded']],[
 ()=>[ph('Videos obligatorios','Cuáles son obligatorios se marca en cada video.'),aqui(),gr('Conductores nuevos','','tut')]]);
P('Q12','Enlaces y redes','Enlaces y redes',()=>{const t=gv('t','Redes sociales');return pag(ph('Enlaces y redes','Los botones de redes del menú de la app y el QR de descarga.'),tabs('t',[['Redes sociales','share_outlined'],['QR de descarga','qr_code_2_rounded']]),CFG[t==='Redes sociales'?t:'Enlaces de descarga']())});
Q('Q13','Cuentas de prueba · herramientas','Cuentas de prueba','I1',[['Cuentas','science_rounded'],['Herramientas','construction_rounded']],[
 ()=>[ph('Herramientas de prueba','Solo para probar. No deciden nada en los viajes reales.'),aqui(),gr('Simulaciones','','luz','sim','vec'),gr('Medir la verificación facial','Compara las fotos ya guardadas de un conductor de Prueba.','cara','<div style="height:10px"></div>'+Se('Conductor de Prueba',['Conductor Prueba 1','Conductor Prueba 2'])+'<div style="height:10px"></div>'+bs('o s|fact_check_outlined|Comparar fotos (1 llamada)|ok:Coincidencia: 96,4 %','o s|badge_outlined|Leer su carné (1 lectura)|ok:Carné leído: todo coincide.')+'<p class="sub" style="margin-top:10px">Última prueba: 06/12.</p>')]]);

const FUN=chip('Funciona',VE),NO=chip('No hace nada',RO),AME=chip('A medias',AM),REP=chip('Repetido',AM);
const REV=[['General',[['Taxi y Delivery habilitado',NO,'Se quita. Se enciende por ciudad en Servicios.'],['Resumen (empresa, país, moneda)','<span class="sub">Solo texto</span>','Se quita.']]],
['Servicios',[['Taxi y Delivery habilitado',NO,'Se quita. Es el mismo de General.']]],
['Pagos',[['Efectivo, Tarjeta, Billetera',NO,'Se quita. Mandan los métodos de cada ciudad, en Pagos / Billetera.']]],
['Operación',[['Segundos de precio fijo',FUN,'Reglas de viajes'],['Duración de la oferta',FUN,'Reglas de viajes'],['Modo de despacho',AME,'Reglas de viajes. «Manual» hacía lo mismo que «Difusión»: se quita.'],['Radio inicial y aumento',AME,'Solo sirven en «Progresivo», que hoy no usas. Aparecen al elegirlo.'],['Interruptores de la app',FUN,'Cada uno a su módulo. Uno no hacía nada: «Nuevo inicio con barra de servicios».'],['Probar mi teléfono',REP,'Conductores. Estaba dos veces y solo cambiaba Prueba.'],['Varios mototaxis a la vez',REP,'Reglas de viajes. Estaba dos veces y solo cambiaba Prueba.'],['Estado de la lluvia',FUN,'Tarifas › Lluvia'],['Documentos por revisar',FUN,'Solicitudes de conductores.'],['Aprobación automática',FUN,'Solicitudes de conductores'],['Pilotos de cara y de carné',chip('Solo pruebas',MO),'Cuentas de prueba › Herramientas']]],
['Tarifas',[['Mínimos y moneda',AME,'Se quitan. Solo actúan si un servicio no tiene tarifa; las reales están en Tarifas.'],['Comisión global',NO,'Se quita. En viajes y entregas la comisión es siempre 0.'],['Radio máximo',NO,'Se quita.']]],
['Soporte',[['Zona horaria y país',NO,'Se quita. Cada ciudad ya tiene los suyos.'],['Teléfono y WhatsApp de soporte',NO,'Se quita. La app no los muestra en ningún lado.']]],
['Seguridad',[['Verificación por SMS',NO,'Se quita. Nunca se conectó una empresa de SMS; hoy se verifica por WhatsApp.']]],
['Admin',[['Publicidad de Google (AdMob)',NO,'Se quita. La app no trae anuncios de Google.']]],
['Redes sociales',[['TikTok, Facebook, Instagram',FUN,'Enlaces y redes']]],
['Asesores de ventas',[['Lista de asesores',REP,'Se quita de aquí. Ya está en Módulos.']]],
['Enlaces de descarga',[['QR y enlaces',FUN,'Enlaces y redes']]],
['Configuración avanzada',[['Búsqueda, ofertas y programados',FUN,'Reglas de viajes'],['Compartir viaje y calificaciones',FUN,'Reglas de viajes'],['SOS, Chat, Llamadas, Lugares guardados',NO,'Se quitan. El SOS y el chat siguen en la app.'],['Versión mínima',NO,'Se quita. La actualización obligatoria está en Builds.'],['Compatibilidad de pagos',NO,'Se quita.'],['Mantenimiento',FUN,'Configuración']]]];
P('Q14','Qué funciona y qué se quita','Configuración',()=>pag(ph('Qué funciona y qué se quita','Revisión de hoy, opción por opción. Esta pantalla es solo para decidir; no va en el panel.'),nota('Con «Prueba» arriba, guardar en Configuración no cambiaba nada: se guardaba en una copia que nadie lee.','am','warning_amber_rounded'),
 REV.map(([t,xs])=>card(tit(t)+xs.map(([a,e,d])=>`<div class="li" style="align-items:flex-start"><span class="x"><span class="t" style="display:block">${h(a)}</span><span class="s">${h(d)}</span></span>${e}</div>`).join(''))).join('')),{});
