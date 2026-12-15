import 'package:flutter/material.dart';
import '../services/cr_announcements_service.dart';
import '../services/app_localizations.dart';
class CrAnnouncementsScreen extends StatefulWidget {
 final String userRole;
 const CrAnnouncementsScreen({super.key,required this.userRole});
 @override State<CrAnnouncementsScreen> createState()=>_CrAnnouncementsScreenState();
}
class _CrAnnouncementsScreenState extends State<CrAnnouncementsScreen>{
 bool loading=true,canPost=false;String? error;List<CrAnnouncement> items=[];List<CrRepresentative> reps=[];
 bool get admin=>widget.userRole=='admin';
 String tr(String value)=>AppLocalizations.of(context).translate(value);
 @override void initState(){super.initState();_load();}
 Future<void> _load() async{
  setState(() {loading=true;error=null;});
  try{final data=await CrAnnouncementsService.load();final r=admin?await CrAnnouncementsService.representatives():<CrRepresentative>[];if(mounted)setState(() {canPost=data['canPost'] as bool;items=data['items'] as List<CrAnnouncement>;reps=r;});}
  catch(e){if(mounted)setState(()=>error=e.toString());}finally{if(mounted)setState(()=>loading=false);}
 }
 Future<void> _compose() async{
  final title=TextEditingController(),body=TextEditingController();final key=GlobalKey<FormState>();
  final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text(tr('Submit CR announcement')),content:SizedBox(width:440,child:Form(key:key,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
   TextFormField(controller:title,maxLength:160,decoration:const InputDecoration(labelText:tr('Title')),validator:(v)=>v==null||v.trim().length<3?'Enter at least 3 characters':null),
   TextFormField(controller:body,minLines:5,maxLines:9,maxLength:6000,decoration:const InputDecoration(labelText:tr('Announcement details')),validator:(v)=>v==null||v.trim().isEmpty?'Details are required':null),
   const SizedBox(height:8),const Text(tr('Your announcement will be reviewed by an administrator before it becomes public.'))
  ])))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text(tr('Cancel'))),FilledButton(onPressed:(){if(key.currentState!.validate())Navigator.pop(ctx,true);},child:const Text(tr('Submit for review')))]));
  if(ok==true){try{await CrAnnouncementsService.submit(title:title.text.trim(),body:body.text.trim());if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text(tr('Sent for admin review.'))));await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}
  title.dispose();body.dispose();
 }
 Future<void> _appoint() async{
  final id=TextEditingController();final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text(tr('Appoint CR representative')),content:TextField(controller:id,decoration:const InputDecoration(labelText:tr('Student ID / Login ID'))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text(tr('Cancel'))),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text(tr('Appoint')))]));
  if(ok==true){try{await CrAnnouncementsService.appoint(id.text.trim());await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}id.dispose();
 }
 Future<void> _review(CrAnnouncement item,String status) async{try{await CrAnnouncementsService.review(item.id,status);await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}
 Future<void> _removeRep(CrRepresentative rep) async{try{await CrAnnouncementsService.removeRepresentative(rep.id);await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}
 String _date(DateTime? d)=>d==null?'':'${d.day}/${d.month}/${d.year}';
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text(tr('CR Announcements')),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh))]),
  floatingActionButton:canPost&&!admin?FloatingActionButton.extended(onPressed:_compose,icon:const Icon(Icons.add),label:const Text(tr('New announcement'))):null,
  body:loading&&items.isEmpty?const Center(child:CircularProgressIndicator()):error!=null&&items.isEmpty?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(error!,textAlign:TextAlign.center),const SizedBox(height:12),FilledButton(onPressed:_load,child:const Text('Retry'))]))):RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(16),children:[
   if(admin)Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[const Expanded(child:Text(tr('CR Representatives'),style:TextStyle(fontWeight:FontWeight.bold,fontSize:16))),FilledButton.icon(onPressed:_appoint,icon:const Icon(Icons.person_add_alt_1),label:const Text(tr('Appoint')))]),
    if(reps.isEmpty)const Text(tr('No CR representatives appointed yet.')),
    for(final rep in reps)ListTile(contentPadding:EdgeInsets.zero,title:Text(rep.name),subtitle:Text('${rep.loginId} • ${rep.batch} • ${rep.departmentName}'),trailing:IconButton(tooltip:tr('Remove appointment'),onPressed:()=>_removeRep(rep),icon:const Icon(Icons.person_remove_alt_1)))
   ]))),
   if(!admin&&!canPost)const Card(child:Padding(padding:EdgeInsets.all(16),child:Text(tr('CR announcements are submitted by appointed class representatives. You can read published announcements here.')))),
   if(admin&&items.any((e)=>e.status=='pending'))const Padding(padding:EdgeInsets.only(top:8,bottom:8),child:Text(tr('Pending review'),style:TextStyle(fontSize:17,fontWeight:FontWeight.bold))),
   if(items.isEmpty)const Padding(padding:EdgeInsets.all(30),child:Center(child:Text(tr('No CR announcements yet.')))),
   for(final item in items)Card(margin:const EdgeInsets.only(bottom:10),child:Padding(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Expanded(child:Text(item.title,style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold))),Chip(label:Text(item.status.toUpperCase()))]),
    Text('${item.authorName} • ${item.batch??''} • ${_date(item.createdAt)}',style:Theme.of(context).textTheme.bodySmall),
    const SizedBox(height:9),Text(item.body),
    if(admin&&item.status=='pending')Align(alignment:Alignment.centerRight,child:Wrap(children:[TextButton(onPressed:()=>_review(item,'rejected'),child:const Text(tr('Reject'))),FilledButton(onPressed:()=>_review(item,'published'),child:const Text(tr('Approve & publish')))])),
    if(admin&&item.status!='pending')Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>CrAnnouncementsService.delete(item.id).then((_)=>_load()),child:const Text(tr('Delete'))))
   ])))
  ])))
 );
}