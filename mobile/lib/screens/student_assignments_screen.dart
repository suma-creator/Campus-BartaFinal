import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import '../services/api_client.dart';

class StudentAssignmentsScreen extends StatefulWidget {
 const StudentAssignmentsScreen({super.key});
 @override State<StudentAssignmentsScreen> createState()=>_StudentAssignmentsScreenState();
}
class _StudentAssignmentsScreenState extends State<StudentAssignmentsScreen>{
 bool loading=true; String? error; List<Map<String,dynamic>> items=[];
 @override void initState(){super.initState();_load();}
 Future<void> _load()async{try{final r=await ApiClient.get('/assignments/student');final list=(r['assignments'] as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();if(mounted)setState(() { items=list; loading=false; error=null; });}catch(e){if(mounted)setState(() { error=e.toString(); loading=false; });}}
 Future<void> _openAssignmentFile(Map<String,dynamic> a) async {
  try {
   final bytes=await ApiClient.getBytes('/assignments/${a['id']}/file');
   final directory=await getTemporaryDirectory();
   final safeName=(a['file_name']?.toString()??'assignment.pdf').replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');
   final file=File('${directory.path}/${a['id']}_$safeName');
   await file.writeAsBytes(bytes,flush:true);
   await OpenFilex.open(file.path);
  } catch(e) {
   if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));
  }
 }
 Future<void> _submit(Map<String,dynamic> a)async{
  final picked=await FilePicker.platform.pickFiles(withData:true,type:FileType.custom,allowedExtensions:['pdf','doc','docx','jpg','jpeg','png']);
  if(picked==null||picked.files.single.bytes==null)return;
  try{await ApiClient.postFile('/assignments/'+a['id'].toString()+'/submit',bytes:picked.files.single.bytes!,filename:picked.files.single.name);await _load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Work submitted successfully')));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Assignments')),body:loading?const Center(child:CircularProgressIndicator()):error!=null?Center(child:Text(error!)):RefreshIndicator(onRefresh:_load,child:items.isEmpty?const Center(child:Text('No assignments available')):ListView.builder(padding:const EdgeInsets.all(14),itemCount:items.length,itemBuilder:(c,i){final a=items[i];final submitted=a['submission_id']!=null;final deadline=DateTime.tryParse(a['deadline']?.toString()??'');final expired=deadline==null||!deadline.isAfter(DateTime.now());return Card(margin:const EdgeInsets.only(bottom:12),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(a['title']??'Assignment',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),const SizedBox(height:5),Text(a['code'].toString()+' · '+a['course_title'].toString()),if((a['instructions']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),child:Text(a['instructions'].toString())),if(a['file_name']!=null)Align(alignment:Alignment.centerLeft,child:TextButton.icon(onPressed:()=>_openAssignmentFile(a),icon:const Icon(Icons.download_outlined),label:Text('Open ${a['file_name']}'))),const SizedBox(height:8),Text('Deadline: '+(deadline?.toLocal().toString()??a['deadline'].toString())),if(submitted)Text('Submitted: '+a['submitted_file'].toString(),style:const TextStyle(color:Colors.green)),const SizedBox(height:8),if(!expired)FilledButton.icon(onPressed:()=>_submit(a),icon:const Icon(Icons.upload_file),label:Text(submitted?'Resubmit work':'Submit work'))else const Chip(avatar:Icon(Icons.lock_outline,size:16),label:Text('Unavailable'))])));})));
}
