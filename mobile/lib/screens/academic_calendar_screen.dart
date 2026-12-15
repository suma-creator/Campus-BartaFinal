import 'package:flutter/material.dart';
import '../services/academic_calendar_service.dart';
import '../services/app_localizations.dart';
import '../theme/app_colors.dart';

class AcademicCalendarScreen extends StatefulWidget {
  final String userRole;
  const AcademicCalendarScreen({super.key, required this.userRole});
  @override
  State<AcademicCalendarScreen> createState()=>_AcademicCalendarScreenState();
}
class _AcademicCalendarScreenState extends State<AcademicCalendarScreen>{
  bool get admin=>widget.userRole=='admin';
  String tr(String s)=>AppLocalizations.of(context).translate(s);
  bool loading=true; String? error; List<CalendarEvent> events=[];
  @override void initState(){super.initState();load();}
  Future<void> load() async{
    setState(() { loading = true; error = null; });
    try{final e=await AcademicCalendarService.load();if(mounted)setState(()=>events=e);}
    catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>loading=false);}
  }
  String date(String value){final d=DateTime.parse(value);const m=['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];return '${d.day} ${m[d.month-1]} ${d.year}';}
  Color color(String t)=>switch(t){'exam'=>Colors.deepOrange,'admission'=>Colors.purple,'registration'=>Colors.blue,'holiday'=>Colors.green,_=>AppColors.primary};
  Future<void> edit([CalendarEvent? old]) async{
    final title=TextEditingController(text:old?.title??'');
    final desc=TextEditingController(text:old?.description??'');
    final place=TextEditingController(text:old?.location??'');
    var type=old?.eventType??'academic';
    var start=DateTime.tryParse(old?.startsOn??'')??DateTime.now();
    var end=DateTime.tryParse(old?.endsOn??'')??start;
    var allDay=old?.allDay??true; var published=old?.isPublished??true;
    final key=GlobalKey<FormState>();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
      Future<void> pick(bool isStart) async{
        final d=await showDatePicker(context:ctx,initialDate:isStart?start:end,firstDate:DateTime(2020),lastDate:DateTime(2040));
        if(d!=null)refresh(() { if(isStart){start=d;if(end.isBefore(start))end=start;}else{end=d.isBefore(start)?start:d;} });
      }
      return AlertDialog(title:Text(tr(old==null?'Add calendar event':'Edit calendar event')),
        content:SizedBox(width:440,child:SingleChildScrollView(child:Form(key:key,child:Column(mainAxisSize:MainAxisSize.min,children:[
          TextFormField(controller:title,maxLength:160,decoration:InputDecoration(labelText:tr('Event title')),validator:(v)=>v==null||v.trim().length<2?tr('Enter an event title'):null),
          DropdownButtonFormField<String>(value:type,decoration:InputDecoration(labelText:tr('Event type')),items:['academic','exam','admission','registration','holiday','other'].map((v)=>DropdownMenuItem(value:v,child:Text(tr(v[0].toUpperCase()+v.substring(1))))).toList(),onChanged:(v)=>refresh(()=>type=v??'academic')),
          ListTile(contentPadding:EdgeInsets.zero,title:Text(tr('Starts')+': ${date(start.toIso8601String().substring(0,10))}'),trailing:const Icon(Icons.calendar_today),onTap:()=>pick(true)),
          ListTile(contentPadding:EdgeInsets.zero,title:Text(tr('Ends')+': ${date(end.toIso8601String().substring(0,10))}'),trailing:const Icon(Icons.event),onTap:()=>pick(false)),
          TextFormField(controller:place,decoration:InputDecoration(labelText:tr('Location (optional)'))),
          TextFormField(controller:desc,maxLines:3,maxLength:3000,decoration:InputDecoration(labelText:tr('Description (optional)'))),
          SwitchListTile(contentPadding:EdgeInsets.zero,value:allDay,title:Text(tr('All-day event')),onChanged:(v)=>refresh(()=>allDay=v)),
          if(admin)SwitchListTile(contentPadding:EdgeInsets.zero,value:published,title:Text(tr('Publish to students and teachers')),onChanged:(v)=>refresh(()=>published=v)),
        ])))),
        actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(tr('Cancel'))),FilledButton(onPressed:(){if(key.currentState!.validate())Navigator.pop(ctx,true);},child:Text(tr('Save')))]);
    }));
    if(ok!=true)return;
    final e=CalendarEvent(id:old?.id??'',title:title.text.trim(),description:desc.text.trim().isEmpty?null:desc.text.trim(),location:place.text.trim().isEmpty?null:place.text.trim(),eventType:type,startsOn:start.toIso8601String().substring(0,10),endsOn:end.toIso8601String().substring(0,10),allDay:allDay,isPublished:published);
    try{await AcademicCalendarService.save(e,create:old==null);if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(tr('Calendar event saved.'))));await load();}}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
  }
  Future<void> remove(CalendarEvent e)async{
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(tr('Delete event?')),content:Text(e.title),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:Text(tr('Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:Text(tr('Delete')))]));
    if(yes==true){try{await AcademicCalendarService.delete(e.id);await load();}catch(x){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(x.toString())));}}
  }
  @override Widget build(BuildContext context){
    final sorted=[...events]..sort((a,b)=>a.startsOn.compareTo(b.startsOn));
    return Scaffold(appBar:AppBar(title:Text(tr('Academic Calendar')),actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),
      floatingActionButton:admin?FloatingActionButton.extended(onPressed:()=>edit(),icon:const Icon(Icons.add),label:Text(tr('Add event'))):null,
      body:RefreshIndicator(onRefresh:load,child:loading&&sorted.isEmpty?ListView(children:const [SizedBox(height:220),Center(child:CircularProgressIndicator())]):error!=null&&sorted.isEmpty?ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(24),children:[const SizedBox(height:80),Text('$error',textAlign:TextAlign.center),FilledButton(onPressed:load,child:Text(tr('Retry')))]):sorted.isEmpty?ListView(physics:const AlwaysScrollableScrollPhysics(),children:[const SizedBox(height:100),const Icon(Icons.event_note_outlined,size:52),const SizedBox(height:12),Text(tr('No academic calendar events have been published yet.'),textAlign:TextAlign.center)]):ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.fromLTRB(16,12,16,90),children:[
        if(loading&&sorted.isNotEmpty)const LinearProgressIndicator(),
        if(error!=null&&sorted.isNotEmpty)MaterialBanner(
          content:Text('${tr('Could not refresh calendar')}: $error'),
          leading:const Icon(Icons.cloud_off_outlined),
          actions:[TextButton(onPressed:load,child:Text(tr('Retry')))],
        ),
        for(final e in sorted)Card(child:ListTile(contentPadding:const EdgeInsets.all(14),leading:Container(width:48,height:56,decoration:BoxDecoration(color:color(e.eventType).withOpacity(.12),borderRadius:BorderRadius.circular(10)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text(DateTime.parse(e.startsOn).day.toString(),style:TextStyle(fontWeight:FontWeight.w800,color:color(e.eventType),fontSize:20)),Text(e.startsOn.substring(5,7),style:TextStyle(color:color(e.eventType),fontSize:10))])),title:Text(e.title,style:const TextStyle(fontWeight:FontWeight.w700)),subtitle:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(date(e.startsOn)+(e.endsOn==e.startsOn?'':' – ${date(e.endsOn)}')),Text(tr(e.eventType[0].toUpperCase()+e.eventType.substring(1)),style:TextStyle(color:color(e.eventType),fontWeight:FontWeight.w600)),if(e.location!=null)Text(e.location!),if(e.description!=null)Text(e.description!),if(admin&&!e.isPublished)Text(tr('Draft / not published'))]),trailing:admin?PopupMenuButton<String>(onSelected:(v)=>v=='edit'?edit(e):remove(e),itemBuilder:(_)=>[PopupMenuItem(value:'edit',child:Text(tr('Edit'))),PopupMenuItem(value:'delete',child:Text(tr('Delete')))]):null)),
      ])));
  }
}