import 'package:flutter/material.dart';
import 'core/admin_responsive.dart';
import 'core/admin_friendly_error.dart';
import 'core/admin_dropdown_field.dart';
import 'core/supabase_client.dart';
import 'core/admin_friendly_labels.dart';
import 'admin_detail_dialogs.dart' show showAdminTripDetail;
import 'core/admin_zone_clock.dart';

/// Servicio del campeonato en español; «*» significa todos los servicios.
String _serviceName(String key) => switch (key) {
      '*' => 'Todos los servicios',
      'moto' => 'Moto (Express y Plus)',
      'motorcycle' => 'Moto Express',
      'motorcycle_comfort' => 'Moto Plus',
      'economy' => 'Auto Express',
      'comfort' => 'Auto Comfort',
      'xl' => 'Auto XL',
      _ => friendlyService(key),
    };

String _championshipStateOf(Map<String,dynamic> row) =>
    row['finalized_at']!=null ? 'Finalizado' :
    _championshipState(row['state']?.toString()??'draft');

String _championshipState(String state) => switch (state) {
      'draft' => 'Borrador',
      'active' => 'Activo',
      'closed' => 'Cerrado',
      _ => state,
    };

/// Admin championships by assigned city and account-bound runtime.
/// Writes are limited to superadmins in the Postgres RPC.
class AdminDriverChampionshipPage extends StatefulWidget {
  const AdminDriverChampionshipPage({
    super.key,required this.channel,required this.zoneId,this.countryCode});
  final String channel;
  final String? zoneId;
  final String? countryCode;
  @override
  State<AdminDriverChampionshipPage> createState() =>
    _AdminDriverChampionshipPageState();
}

class _AdminDriverChampionshipPageState
    extends State<AdminDriverChampionshipPage> {
  final _title=TextEditingController(text:'Campeonato Express');
  final _first=TextEditingController();
  final _second=TextEditingController();
  final _third=TextEditingController();
  final _goal1=TextEditingController(text:'20');
  final _goal2=TextEditingController(text:'15');
  final _goal3=TextEditingController(text:'10');
  final _rules=TextEditingController(text:
    'Solo cuentan viajes completados y válidos en la zona y servicio. '
    'Los viajes cancelados no suman. Los premios se entregan después de validar los resultados.');
  late Future<List<Map<String,dynamic>>> _future;
  String? _id;
  String _service='*',_state='draft';
  DateTime _starts=DateTime.now();
  DateTime _ends=DateTime.now().add(const Duration(days:14));
  bool _saving=false;
  String? _rankId;
  String _rankService='*';
  Future<Map<String,dynamic>>? _rankFuture;

  @override
  void initState(){super.initState();_reload();}
  @override
  void didUpdateWidget(covariant AdminDriverChampionshipPage oldWidget){
    super.didUpdateWidget(oldWidget);
    if(oldWidget.channel!=widget.channel||oldWidget.zoneId!=widget.zoneId){
      _newRecord();_reload();
    }
  }
  @override
  void dispose(){
    _title.dispose();_first.dispose();_second.dispose();
    _third.dispose();_goal1.dispose();_goal2.dispose();_goal3.dispose();
    _rules.dispose();super.dispose();
  }
  void _reload(){
    _future=()async{
      if(widget.zoneId==null) return <Map<String,dynamic>>[];
      final raw=await supabase.rpc('admin_driver_championship_list',params:{
        'p_zone_id':widget.zoneId,'p_channel':widget.channel});
      final list=raw is List?raw.whereType<Map>()
        .map((x)=>Map<String,dynamic>.from(x)).toList()
        :<Map<String,dynamic>>[];
      // El ranking se muestra para el campeonato elegido (por defecto, el activo).
      if(list.isNotEmpty&&!list.any((c)=>c['id']?.toString()==_rankId)){
        final activeOne=list.where((c)=>c['state']=='active');
        _rankId=(activeOne.isNotEmpty?activeOne.first:list.first)['id']?.toString();
        _rankService='*';
      }
      if(list.isEmpty)_rankId=null;
      _loadRanking();
      return list;
    }();
  }
  void _loadRanking(){
    final id=_rankId;
    if(id==null){_rankFuture=null;return;}
    _rankFuture=()async{
      final raw=await supabase.rpc('admin_driver_championship_ranking',params:{
        'p_championship_id':id,'p_service_key':_rankService});
      return raw is Map?Map<String,dynamic>.from(raw):<String,dynamic>{};
    }();
  }
  void _newRecord(){
    _id=null;_service='*';_state='draft';
    _starts=zoneNow();_ends=zoneNow().add(const Duration(days:14));
    _title.text='Campeonato Express';_first.clear();_second.clear();
    _third.clear();_goal1.text='20';_goal2.text='15';_goal3.text='10';
    _rules.text='Solo viajes completados y válidos. '
      'Los viajes cancelados no suman. Premios sujetos a revisión.';
    if(mounted)setState((){});
  }
  void _open(Map<String,dynamic> item){
    setState((){
      _id=item['id']?.toString();
      _title.text=item['title']?.toString()??'';
      _service=item['service_key']?.toString()??'*';
      _state=item['state']?.toString()??'draft';
      _starts=championshipDay(item['starts_at'])??zoneNow();
      _ends=championshipDay(item['ends_at'],end:true)
        ??zoneNow().add(const Duration(days:14));
      _first.text=item['first_prize']?.toString()??'';
      _second.text=item['second_prize']?.toString()??'';
      _third.text=item['third_prize']?.toString()??'';
      _goal1.text=(item['goal_first']??50).toString();
      _goal2.text=(item['goal_second']??30).toString();
      _goal3.text=(item['goal_third']??10).toString();
      _rules.text=item['rules']?.toString()??'';
    });
  }
  String _format(DateTime d)=>d.day.toString().padLeft(2,'0')+'/'
    +d.month.toString().padLeft(2,'0')+'/'+d.year.toString();
  Future<void> _pick(bool beginning) async {
    final initial=beginning?_starts:_ends;
    final chosen=await showDatePicker(context:context,
      initialDate:initial,firstDate:DateTime(2025),
      lastDate:DateTime(2035),helpText:beginning?'Fecha de inicio':'Fecha de fin');
    if(chosen==null||!mounted)return;
    setState((){
      if(beginning) _starts=chosen;
      else _ends=chosen;
    });
  }
  Future<bool> _save() async {
    if(_saving || widget.zoneId==null)return false;
    if(_title.text.trim().length<4||_ends.isBefore(_starts)){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:Text('Escribe un nombre y fechas válidas.')));return false;
    }
    final goals=[_goal1,_goal2,_goal3].map((c)=>int.tryParse(c.text.trim())).toList();
    if(goals.any((g)=>g==null||g<1||g>1000)){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:Text('Las metas deben ser números entre 1 y 1000 viajes.')));return false;
    }
    setState(()=>_saving=true);
    try {
      // De medianoche a medianoche de la ciudad; el último día cuenta completo.
      final start=zoneInstant(DateTime(_starts.year,_starts.month,_starts.day));
      final end=zoneInstant(DateTime(_ends.year,_ends.month,_ends.day+1));
      final response=await supabase.rpc('admin_driver_championship_save',params:{
        'p_id':_id,'p_zone_id':widget.zoneId,'p_channel':widget.channel,
        'p_service_key':_service,'p_title':_title.text.trim(),
        'p_starts_at':start.toIso8601String(),
        'p_ends_at':end.toIso8601String(),'p_state':_state,
        'p_first_prize':_first.text.trim(),
        'p_second_prize':_second.text.trim(),
        'p_third_prize':_third.text.trim(),
        'p_rules':_rules.text.trim(),
        'p_goal_first':int.tryParse(_goal1.text.trim()),
        'p_goal_second':int.tryParse(_goal2.text.trim()),
        'p_goal_third':int.tryParse(_goal3.text.trim()),
      });
      if(!mounted)return true;
      _id=(response is Map?response['id']:null)?.toString();
      if(_id!=null){_rankId=_id;_rankService='*';}
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:Text('Campeonato guardado correctamente.')));
      return true;
    }catch(e){
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:Text('No se pudo guardar: '+ friendlyError(e))));
      return false;
    }finally{
      if(mounted)setState(()=>_saving=false);
    }
  }
  Widget _input(String label,TextEditingController controller,
    {int maxLines=1})=>TextField(controller:controller,maxLines:maxLines,
      decoration:InputDecoration(labelText:label),
    );
  Widget _numberInput(String label,TextEditingController controller)=>
    TextField(controller:controller,keyboardType:TextInputType.number,
      decoration:InputDecoration(labelText:label,suffixText:'viajes'));

  String _dateTime(DateTime d)=>_format(d)+' '+d.hour.toString().padLeft(2,'0')
    +':'+d.minute.toString().padLeft(2,'0');

  /// Finalizar: elige la hora de cierre, revisa los ganadores y avisa a los conductores.
  Future<void> _finalize(Map<String,dynamic> row) async {
    final id=row['id']?.toString();
    if(id==null)return;
    DateTime? closeAt; // null = ahora
    bool notify=true,busy=false;
    Future<Map<String,dynamic>> preview()async{
      final raw=await supabase.rpc('admin_driver_championship_finalize_preview',
        params:{'p_id':id,'p_closed_at':closeAt==null?null:zoneInstant(closeAt!).toIso8601String()});
      return Map<String,dynamic>.from(raw as Map);
    }
    var future=preview();
    await showDialog<void>(context:context,builder:(dialogContext)=>
      StatefulBuilder(builder:(context,setLocal){
        return AlertDialog(
          title:const Text('Finalizar campeonato'),
          content:SizedBox(width:520,child:SingleChildScrollView(child:
            FutureBuilder<Map<String,dynamic>>(future:future,builder:(context,snap){
              if(snap.connectionState!=ConnectionState.done)
                return const Padding(padding:EdgeInsets.all(24),
                  child:Center(child:CircularProgressIndicator()));
              if(snap.hasError)
                return Text('No se pudo calcular: '+friendlyError(snap.error));
              final d=snap.data!;
              final winners=d['winners'] is List?List.from(d['winners'] as List):[];
              final top=d['top'] is List?List.from(d['top'] as List):[];
              final goals=d['goals'] is Map?Map<String,dynamic>.from(d['goals'] as Map):<String,dynamic>{};
              final medal=['🥇','🥈','🥉'];
              return Column(mainAxisSize:MainAxisSize.min,
                crossAxisAlignment:CrossAxisAlignment.start,children:[
                Text(d['title']?.toString()??'',style:const TextStyle(
                  fontWeight:FontWeight.w900,fontSize:16)),
                const SizedBox(height:10),
                Wrap(spacing:10,runSpacing:8,crossAxisAlignment:WrapCrossAlignment.center,children:[
                  Text('Cierre: '+(closeAt==null?'ahora (':'')
                    +_dateTime(zoneParse(d['closed_at'])??zoneNow())
                    +(closeAt==null?')':''),
                    style:const TextStyle(fontWeight:FontWeight.w700)),
                  OutlinedButton.icon(
                    icon:const Icon(Icons.schedule,size:18),
                    label:const Text('Elegir hora de cierre'),
                    onPressed:()async{
                      final day=await showDatePicker(context:context,
                        initialDate:closeAt??zoneNow(),
                        firstDate:DateTime(2025),lastDate:DateTime(2035),
                        helpText:'Día de cierre');
                      if(day==null||!context.mounted)return;
                      final time=await showTimePicker(context:context,
                        initialTime:TimeOfDay.fromDateTime(closeAt??zoneNow()));
                      if(time==null)return;
                      closeAt=DateTime(day.year,day.month,day.day,time.hour,time.minute);
                      future=preview();setLocal((){});
                    }),
                ]),
                const SizedBox(height:6),
                Text('Solo cuentan los viajes completados hasta esa hora. '
                  'Metas: 1.º ${goals['first']} · 2.º ${goals['second']} · 3.º ${goals['third']} viajes.',
                  style:const TextStyle(color:Color(0xFF667085),fontSize:12)),
                const SizedBox(height:12),
                const Text('Ganadores',style:TextStyle(fontWeight:FontWeight.w900)),
                if(winners.isEmpty)
                  const Text('Nadie alcanzó la meta de ningún puesto con esta hora de cierre.',
                    style:TextStyle(color:Color(0xFFB42318))),
                for(final w in winners)
                  Padding(padding:const EdgeInsets.only(top:6),child:Text(
                    '${medal[((w['place'] as num).toInt()-1).clamp(0,2)]} '
                    '${w['name']} · ${w['rides']} viajes · premio: '
                    '${(w['prize']??'').toString().isEmpty?'—':w['prize']}')),
                const SizedBox(height:12),
                const Text('Clasificación al cierre',style:TextStyle(fontWeight:FontWeight.w900)),
                for(final r in top.take(6))
                  Text('${r['position']}. ${r['name']} · ${r['rides']} viajes'),
                const SizedBox(height:12),
                CheckboxListTile(
                  contentPadding:EdgeInsets.zero,controlAffinity:ListTileControlAffinity.leading,
                  value:notify,
                  onChanged:(v){notify=v??true;setLocal((){});},
                  title:Text('Avisar a los conductores (${d['participants']} participantes)'),
                  subtitle:const Text('Los ganadores reciben «¡Ganaste!» con su premio y el resto recibe el resultado.')),
                const Text('Al finalizar, el campeonato se cierra, el ranking queda congelado y ya no se puede editar.',
                  style:TextStyle(color:Color(0xFFB42318),fontSize:12,fontWeight:FontWeight.w700)),
              ]);
            }))),
          actions:[
            TextButton(onPressed:busy?null:()=>Navigator.pop(dialogContext),
              child:const Text('Cancelar')),
            FilledButton.icon(
              icon:const Icon(Icons.flag_outlined),
              label:Text(busy?'Finalizando…':'Finalizar campeonato'),
              onPressed:busy?null:()async{
                busy=true;setLocal((){});
                try{
                  final res=await supabase.rpc('admin_driver_championship_finalize',
                    params:{'p_id':id,'p_closed_at':closeAt==null?null:zoneInstant(closeAt!).toIso8601String(),
                      'p_notify':notify});
                  final sent=(res is Map?res['notified']:null)??0;
                  if(dialogContext.mounted)Navigator.pop(dialogContext);
                  if(mounted){
                    setState(_reload);
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content:Text('Campeonato finalizado. Avisos enviados: $sent.')));
                  }
                }catch(e){
                  busy=false;
                  if(context.mounted){
                    setLocal((){});
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content:Text('No se pudo finalizar: '+friendlyError(e))));
                  }
                }
              }),
          ]);
      }));
  }

  /// Crear o editar en una ventana emergente (el formulario ya no ocupa la página).
  Future<void> _showEditor({Map<String,dynamic>? item,Map<String,dynamic>? nextFrom}) async {
    if(nextFrom!=null){
      _newRecord();
      final base=championshipDay(nextFrom['ends_at'])??zoneNow();
      final first=DateTime(base.year,base.month,base.day);
      final lastDay=DateTime(first.year,first.month+1,0).day;
      _starts=first;
      _ends=DateTime(first.year,first.month,lastDay<30?lastDay:30);
      _service=nextFrom['service_key']?.toString()??'*';
      _title.text=nextFrom['title']?.toString()??'Campeonato Express';
      _rules.text=nextFrom['rules']?.toString()??_rules.text;
      _goal1.text=(nextFrom['goal_first']??20).toString();
      _goal2.text=(nextFrom['goal_second']??15).toString();
      _goal3.text=(nextFrom['goal_third']??10).toString();
      _state='draft';
    }else if(item==null){_newRecord();}else{_open(item);}
    await showDialog<void>(context:context,builder:(dialogContext)=>
      StatefulBuilder(builder:(context,setLocal){
        void both(VoidCallback fn){setState(fn);setLocal((){});}
        return AlertDialog(
          title:Text(_id==null?'Crear campeonato':'Editar campeonato'),
          content:SizedBox(width:520,child:SingleChildScrollView(child:Column(
            mainAxisSize:MainAxisSize.min,
            crossAxisAlignment:CrossAxisAlignment.start,children:[
            _input('Nombre del campeonato',_title),
            const SizedBox(height:12),
            AdminDropdownField<String>(
              initialValue:_service,
              decoration:const InputDecoration(labelText:'Servicio'),
              items:const [
                DropdownMenuItem(value:'*',child:Text('Todos los servicios')),
                DropdownMenuItem(value:'moto',child:Text('Moto (Express y Plus)')),
                DropdownMenuItem(value:'motorcycle',child:Text('Solo Moto Express')),
                DropdownMenuItem(value:'motorcycle_comfort',child:Text('Solo Moto Plus')),
                DropdownMenuItem(value:'economy',child:Text('Auto Express')),
                DropdownMenuItem(value:'comfort',child:Text('Auto Comfort')),
                DropdownMenuItem(value:'xl',child:Text('Auto XL')),
              ],onChanged:(v)=>both(()=>_service=v??'*')),
            const SizedBox(height:12),
            Wrap(spacing:12,runSpacing:10,children:[
              OutlinedButton.icon(
                onPressed:()async{await _pick(true);setLocal((){});},
                icon:const Icon(Icons.calendar_month_outlined),
                label:Text('Inicio: '+_format(_starts))),
              OutlinedButton.icon(
                onPressed:()async{await _pick(false);setLocal((){});},
                icon:const Icon(Icons.calendar_month_outlined),
                label:Text('Fin: '+_format(_ends))),
            ]),
            const SizedBox(height:12),
            AdminDropdownField<String>(
              initialValue:_state,
              decoration:const InputDecoration(labelText:'Estado'),
              items:const [
                DropdownMenuItem(value:'draft',child:Text('Borrador · no visible')),
                DropdownMenuItem(value:'active',child:Text('Activo · visible durante las fechas')),
                DropdownMenuItem(value:'closed',child:Text('Cerrado · no visible')),
              ],onChanged:(v)=>both(()=>_state=v??'draft')),
            const SizedBox(height:17),
            const Text('Premios para los 3 ganadores',
              style:TextStyle(fontWeight:FontWeight.w900)),
            const SizedBox(height:9),
            _input('🥇 Primer lugar (ej. 50.000 CLP + bono)',_first),
            const SizedBox(height:9),
            _input('🥈 Segundo lugar',_second),
            const SizedBox(height:9),
            _input('🥉 Tercer lugar',_third),
            const SizedBox(height:17),
            const Text('Metas de viajes para ganar cada puesto',
              style:TextStyle(fontWeight:FontWeight.w900)),
            const SizedBox(height:4),
            const Text('Cada puesto se entrega solo si el conductor llega a su meta. '
              'Los conductores ven estas metas en la app.',
              style:TextStyle(color:Color(0xFF667085),fontSize:12)),
            const SizedBox(height:9),
            Row(children:[
              Expanded(child:_numberInput('🥇 1.er lugar',_goal1)),
              const SizedBox(width:9),
              Expanded(child:_numberInput('🥈 2.º lugar',_goal2)),
              const SizedBox(width:9),
              Expanded(child:_numberInput('🥉 3.er lugar',_goal3)),
            ]),
            const SizedBox(height:13),
            _input('Reglas y condiciones',_rules,maxLines:3),
            const SizedBox(height:10),
            const Text('Cada mes empieza de cero. Los conductores deben aceptar las reglas al empezar. '
              'La clasificación se calcula desde viajes reales completados. '
              'No se generan pagos automáticos y la clasificación solo es visible '
              'a conductores aprobados de la misma zona y entorno.',
              style:TextStyle(color:Color(0xFF667085),fontSize:12)),
          ]))),
          actions:[
            TextButton(onPressed:()=>Navigator.pop(dialogContext),
              child:const Text('Cancelar')),
            FilledButton.icon(
              onPressed:_saving?null:()async{
                setLocal((){});
                final ok=await _save();
                if(ok&&dialogContext.mounted)Navigator.pop(dialogContext);
              },
              icon:const Icon(Icons.save_outlined),
              label:Text(_saving?'Guardando…':'Guardar campeonato')),
          ],
        );
      }));
  }

  /// Ventana con todos los viajes del conductor que cuentan en este campeonato.
  Future<void> _showDriverTrips(Map<String,dynamic> row) async {
    final id=_rankId;
    if(id==null)return;
    final future=()async{
      final raw=await supabase.rpc('admin_driver_championship_driver_trips',params:{
        'p_championship_id':id,'p_driver_id':row['driver_id'],
        'p_service_key':_rankService});
      return raw is Map?Map<String,dynamic>.from(raw):<String,dynamic>{};
    }();
    String when(Object? raw){
      final d=zoneParse(raw);
      if(d==null)return '';
      return _format(d)+' '+d.hour.toString().padLeft(2,'0')+':'
        +d.minute.toString().padLeft(2,'0');
    }
    String money(Object? amount,Object? currency){
      final n=amount is num?amount:num.tryParse(amount?.toString()??'');
      if(n==null)return '—';
      final c=(currency?.toString()??'').toUpperCase();
      final text=n==n.roundToDouble()?n.toInt().toString():n.toStringAsFixed(2);
      return (c=='CLP'?'\$ ':c=='BOB'?'Bs ':'')+text;
    }
    String payment(Object? m)=>switch(m?.toString()){
      'cash'=>'Efectivo','qr'=>'QR','wallet'=>'Billetera','card'=>'Tarjeta',
      final v when v!=null&&v.isNotEmpty=>v,_=>''};
    await showDialog<void>(context:context,builder:(dialogContext)=>AlertDialog(
      title:Text('Viajes de '+(row['name']?.toString()??'conductor')),
      content:SizedBox(width:560,height:460,child:FutureBuilder<Map<String,dynamic>>(
        future:future,
        builder:(context,snap){
          if(snap.connectionState!=ConnectionState.done)
            return const Center(child:CircularProgressIndicator());
          if(snap.hasError)
            return Text('No se pudieron cargar los viajes: '+friendlyError(snap.error));
          final data=snap.data??<String,dynamic>{};
          final trips=(data['trips'] is List)
            ?(data['trips'] as List).whereType<Map>()
                .map((x)=>Map<String,dynamic>.from(x)).toList()
            :<Map<String,dynamic>>[];
          final total=(data['total'] as num?)?.toInt()??trips.length;
          if(trips.isEmpty)
            return const Center(child:Text('Este conductor aún no tiene viajes en el campeonato.'));
          return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(total.toString()+' viajes completados en el campeonato'
              +(total>trips.length?' (se muestran los últimos '+trips.length.toString()+')':'')
              +' · '+_serviceName(data['service_key']?.toString()??'*'),
              style:const TextStyle(fontWeight:FontWeight.w800)),
            const SizedBox(height:8),
            Expanded(child:ListView.separated(
              itemCount:trips.length,
              separatorBuilder:(_,__)=>const Divider(height:1),
              itemBuilder:(context,i){
                final t=trips[i];
                final km=(t['distance_km'] as num?)?.toDouble();
                return ListTile(
                  dense:true,
                  isThreeLine:true,
                  leading:Text('#'+(total-i).toString()),
                  title:Text(when(t['completed_at'])+' · '
                    +_serviceName(t['service_key']?.toString()??'')),
                  subtitle:Text(
                    'Pasajero: '+(t['passenger_name']?.toString()??'—')+'\n'
                    +(t['pickup']?.toString()??'—')+'  →  '
                    +(t['destination']?.toString()??'—')
                    +(km!=null?'\n'+km.toStringAsFixed(1)+' km':'')
                    +(payment(t['payment_method']).isNotEmpty
                      ?' · '+payment(t['payment_method']):''),
                    maxLines:4,overflow:TextOverflow.ellipsis),
                  trailing:Row(mainAxisSize:MainAxisSize.min,children:[
                    Text(money(t['fare'],t['currency']),
                      style:const TextStyle(fontWeight:FontWeight.w900)),
                    const SizedBox(width:6),
                    const Icon(Icons.chevron_right_rounded,size:20),
                  ]),
                  // Detalle completo del viaje (hora, ruta, pago, conductor, etc.).
                  onTap:()=>showAdminTripDetail(context,
                    t['trip_id'].toString(),channel:widget.channel),
                );
              })),
          ]);
        })),
      actions:[TextButton(onPressed:()=>Navigator.pop(dialogContext),
        child:const Text('Cerrar'))],
    ));
  }

  /// Ranking del campeonato elegido, con filtro por servicio cuando es de «todos».
  Widget _rankingCard(List<Map<String,dynamic>> records){
    if(_rankId==null||_rankFuture==null)return const SizedBox.shrink();
    final champ=records.firstWhere((c)=>c['id']?.toString()==_rankId,
      orElse:()=><String,dynamic>{});
    final allServices=champ['service_key']?.toString()=='*';
    const services=[['*','Todos'],['moto','Moto (Express y Plus)'],
      ['motorcycle','Moto Express'],['motorcycle_comfort','Moto Plus'],
      ['economy','Auto Express'],['comfort','Auto Comfort'],['xl','Auto XL']];
    return Card(child:Padding(padding:const EdgeInsets.all(16),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          const Icon(Icons.leaderboard_outlined,color:Color(0xFF2563EB)),
          const SizedBox(width:10),
          Expanded(child:Text('Los 10 mejores · '+(champ['title']?.toString()??''),
            style:const TextStyle(fontSize:16,fontWeight:FontWeight.w900))),
          IconButton(tooltip:'Actualizar ranking',
            onPressed:()=>setState(_loadRanking),
            icon:const Icon(Icons.refresh_rounded)),
        ]),
        Text(allServices
            ?'Campeonato de todos los servicios · ve el ranking de cada uno'
            :'Servicio: '+_serviceName(champ['service_key']?.toString()??'*'),
          style:const TextStyle(fontSize:12,color:Color(0xFF667085))),
        if(allServices)...[
          const SizedBox(height:10),
          Wrap(spacing:8,runSpacing:6,children:[
            for(final sv in services)
              ChoiceChip(
                label:Text(sv[1]),
                selected:_rankService==sv[0],
                onSelected:(_)=>setState((){_rankService=sv[0];_loadRanking();}),
              ),
          ]),
        ],
        const SizedBox(height:12),
        FutureBuilder<Map<String,dynamic>>(
          future:_rankFuture,
          builder:(context,snap){
            if(snap.connectionState!=ConnectionState.done)
              return const Padding(padding:EdgeInsets.all(16),
                child:Center(child:CircularProgressIndicator()));
            if(snap.hasError)
              return Text('No se pudo cargar la clasificación: '+friendlyError(snap.error));
            final rows=((snap.data?['rows']) is List)
              ?(snap.data!['rows'] as List).whereType<Map>()
                  .map((x)=>Map<String,dynamic>.from(x)).take(10).toList()
              :<Map<String,dynamic>>[];
            if(rows.isEmpty)
              return const Text('Todavía no hay conductores en la clasificación.');
            const medals=['🥇','🥈','🥉'];
            return Column(children:[
              for(final r in rows)
                ListTile(
                  dense:true,
                  leading:SizedBox(width:44,child:Text(
                    (r['position'] as num)<=3
                      ?medals[(r['position'] as num).toInt()-1]
                      :'#'+r['position'].toString(),
                    maxLines:1,softWrap:false,overflow:TextOverflow.visible,
                    // Medallas un poco más grandes; el número de puesto, discreto.
                    style:TextStyle(
                      fontSize:(r['position'] as num)<=3?20:14,
                      fontWeight:FontWeight.w700,
                      color:const Color(0xFF475467)))),
                  title:Text(r['name']?.toString()??'Conductor'),
                  trailing:Row(mainAxisSize:MainAxisSize.min,children:[
                    Text(r['rides'].toString()+' viajes',
                      style:const TextStyle(fontWeight:FontWeight.w800)),
                    const SizedBox(width:6),
                    const Icon(Icons.chevron_right_rounded,size:20),
                  ]),
                  onTap:()=>_showDriverTrips(r),
                ),
            ]);
          }),
      ])));
  }
  @override
  Widget build(BuildContext context){
    if(widget.zoneId==null)
      return const Center(child:Text('Selecciona una ciudad para continuar.'));
    return FutureBuilder<List<Map<String,dynamic>>>(
      future:_future,
      builder:(context,snapshot){
        if(snapshot.connectionState!=ConnectionState.done)
          return const Center(child:CircularProgressIndicator());
        if(snapshot.hasError)
          return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
            Text('No se pudieron cargar los campeonatos: '+friendlyError(snapshot.error)),
            TextButton(onPressed:()=>setState(_reload),
              child:const Text('Reintentar')),
          ]));
        final records=snapshot.data??<Map<String,dynamic>>[];
        return ListView(padding:const EdgeInsets.all(22),children:[
          AdminBar(children:[
            const Icon(Icons.emoji_events_outlined,color:Color(0xFF2563EB),size:30),
            const SizedBox(width:12),
            const Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('Campeonato Express',style:TextStyle(
                fontSize:21,fontWeight:FontWeight.w900)),
              Text('Clasificación de viajes por ciudad y servicio, con premios configurables',
                style:TextStyle(fontSize:12,color:Color(0xFF667085))),
            ])),
            FilledButton.icon(onPressed:()=>_showEditor(),
              icon:const Icon(Icons.add),label:const Text('Crear campeonato')),
          ]),
          const SizedBox(height:16),
          Card(child:Padding(padding:const EdgeInsets.all(16),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text('Campeonatos de esta zona · '+(widget.channel=='preview'
                ?'PRUEBA':'PRODUCCIÓN'),
                style:const TextStyle(fontWeight:FontWeight.w800)),
              const SizedBox(height:10),
              if(records.isEmpty)const Text('Todavía no se ha creado un campeonato.'),
              for(final row in records)
                AdminRowWithActions(
                  leading:const Icon(Icons.emoji_events_outlined),
                  selected:_rankId==row['id']?.toString(),
                  body:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Text(row['title']?.toString()??'',
                      style:const TextStyle(fontWeight:FontWeight.w700)),
                    Text(
                      _serviceName(row['service_key']?.toString()??'*')+
                      ' · '+_championshipStateOf(row)+
                      ' · metas '+(row['goal_first']??50).toString()+'/'+
                      (row['goal_second']??30).toString()+'/'+
                      (row['goal_third']??10).toString()+' viajes',
                      style:const TextStyle(fontSize:12.5,color:Color(0xFF667085))),
                  ]),
                  actions:[
                    TextButton.icon(
                      onPressed:()=>_showEditor(nextFrom:row),
                      icon:const Icon(Icons.event_repeat_outlined,size:18),
                      label:const Text('Crear el mes siguiente')),
                    if(row['finalized_at']==null)
                      TextButton.icon(
                        onPressed:()=>_finalize(row),
                        icon:const Icon(Icons.flag_outlined,size:18),
                        label:const Text('Finalizar')),
                    if(row['finalized_at']==null)
                      IconButton(tooltip:'Editar',
                        icon:const Icon(Icons.edit_outlined),
                        onPressed:()=>_showEditor(item:row)),
                  ],
                  onTap:()=>setState((){
                    _rankId=row['id']?.toString();_rankService='*';_loadRanking();
                  }),
                ),
            ]))),
          const SizedBox(height:15),
          _rankingCard(records),
        ]);
      },
    );
  }
}

/// Día de la ciudad de un campeonato. Los antiguos se guardaron a las 00:00 UTC y su día es ese.
/// [end]: el fin guardado es la medianoche siguiente; devuelve el último día que cuenta.
DateTime? championshipDay(Object? raw,{bool end=false}){
  final at=DateTime.tryParse(raw?.toString()??'')?.toUtc();
  if(at==null)return null;
  final wall=at.hour==0&&at.minute==0&&at.second==0
    ?DateTime(at.year,at.month,at.day):zoneLocal(at);
  final d=end?wall.subtract(const Duration(seconds:1)):wall;
  return DateTime(d.year,d.month,d.day);
}
