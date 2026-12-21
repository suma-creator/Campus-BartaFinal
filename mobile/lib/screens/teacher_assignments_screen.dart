import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import '../services/api_client.dart';

class TeacherAssignmentsScreen extends StatefulWidget {
 const TeacherAssignmentsScreen({super.key});
 @override State<TeacherAssignmentsScreen> createState()=>_TeacherAssignmentsScreenState();
}
class _TeacherAssignmentsScreenState extends State<TeacherAssignmentsScreen>{
 bool loading=true,saving=false; List<Map<String,dynamic>> courses=[],items=[]; String? error;
 final title=TextEditingController(),instructions=TextEditingController();
 String? courseId,batch; DateTime? deadline; PlatformFile? file;
 @override void initState(){super.initState();_load();}
 @override void dispose(){title.dispose();instructions.dispose();super.dispose();}
 Future<void> _load() async {try{
  final r=await Future.wait([ApiClient.get('/assignments/teacher/courses'),ApiClient.get('/assignments/teacher')]);
  courses=(r[0]['courses'] as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  items=(r[1]['assignments'] as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  if(mounted)setState(()=>loading=false);
 }catch(e){if(mounted)setState(() { loading=false; error=e.toString(); });}}
 Future<void> _chooseFile() async {final r=await FilePicker.platform.pickFiles(withData:true,type:FileType.custom,allowedExtensions:['pdf','doc','docx','jpg','jpeg','png']);if(r!=null&&mounted)setState(()=>file=r.files.single);}
 Future<void> _create() async {
  if(courseId==null||batch==null||title.text.trim().length<3||deadline==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Course, title and deadline are required')));return;}
  setState(()=>saving=true);
  try{
   final fields={'course_id':courseId!,'batch':batch!,'title':title.text.trim(),'instructions':instructions.text.trim(),'deadline':deadline!.toUtc().toIso8601String()};
   if(file?.bytes!=null){await ApiClient.postFile('/assignments',bytes:file!.bytes!,filename:file!.name,fields:fields);}
   else {await ApiClient.post('/assignments',body:fields);}
   title.clear();instructions.clear();if(mounted)setState(()=>file=null);
   await _load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Assignment published. Students will be notified.')));
  }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
  finally{if(mounted)setState(()=>saving=false);}
 }
 Future<void> _deleteAssignment(Map<String,dynamic> assignment) async {
  final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
   title:const Text('Delete assignment?'),
   content:Text('Delete “${assignment['title']}”? This will permanently remove the assignment, every student submission, and uploaded files. This cannot be undone.'),
   actions:[
    TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
    FilledButton.icon(onPressed:()=>Navigator.pop(ctx,true),icon:const Icon(Icons.delete_outline),label:const Text('Delete')),
   ],
  ));
  if(yes!=true)return;
  try{
   await ApiClient.delete('/assignments/${assignment['id']}');
   if(!mounted)return;
   setState(()=>items.removeWhere((item)=>item['id'].toString()==assignment['id'].toString()));
   ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Assignment and student submissions deleted.')));
  }catch(e){
   if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));
  }
 }
 Future<void> _openSubmissionFile(Map<String,dynamic> submission) async {
  try {
   final bytes=await ApiClient.getBytes('/assignments/submission/${submission['id']}/file');
   final directory=await getTemporaryDirectory();
   final safeName=(submission['file_name']?.toString()??'submission.pdf').replaceAll(RegExp(r'[^a-zA-Z0-9._-]'),'_');
   final file=File('${directory.path}/${submission['id']}_$safeName');
   await file.writeAsBytes(bytes,flush:true);
   await OpenFilex.open(file.path);
  } catch(e) {
   if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));
  }
 }
 Future<void> _showSubmissions(Map<String,dynamic> assignment) async {
  try {
   final result=await ApiClient.get('/assignments/${assignment['id']}/submissions');
   final submissions=(result['submissions'] as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
   if(!mounted)return;
   showModalBottomSheet<void>(context:context,showDragHandle:true,isScrollControlled:true,builder:(sheetContext)=>SafeArea(
    child:Padding(padding:const EdgeInsets.all(16),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     Text('Submissions · ${assignment['title']}',style:Theme.of(sheetContext).textTheme.titleLarge),
     const SizedBox(height:10),
     if(submissions.isEmpty) const Padding(padding:EdgeInsets.all(20),child:Text('No students have submitted yet.'))
     else Flexible(child:ListView.separated(shrinkWrap:true,itemCount:submissions.length,separatorBuilder:(_,__)=>const Divider(),itemBuilder:(context,index){
      final submission=submissions[index];
      return ListTile(leading:const Icon(Icons.description_outlined),title:Text(submission['name']?.toString()??'Student'),subtitle:Text('${submission['file_name']} · ${submission['submitted_at']}'),trailing:IconButton(tooltip:'Open submission',icon:const Icon(Icons.download_outlined),onPressed:()=>_openSubmissionFile(submission)));
     }))
    ]))));
  } catch(e) {
   if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));
  }
 }
 Future<void> _newAssignment() async {
  if(courses.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('No assigned course found')));return;}
  courseId=courses.first['course_id'].toString();batch=courses.first['batch'].toString();deadline=DateTime.now().add(const Duration(days:7));
  await showModalBottomSheet<void>(context:context,isScrollControlled:true,showDragHandle:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,setSheet)=>Padding(
   padding:EdgeInsets.fromLTRB(18,8,18,MediaQuery.of(ctx).viewInsets.bottom+20),
   child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,mainAxisSize:MainAxisSize.min,children:[
    const Text('Create assignment',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
    DropdownButtonFormField<String>(value:'${courseId!}|${batch!}',decoration:const InputDecoration(labelText:'Assigned course'),items:courses.map((c)=>DropdownMenuItem(value:c['course_id'].toString()+'|'+c['batch'].toString(),child:Text(c['code'].toString()+' · '+c['batch'].toString()))).toList(),onChanged:(v){if(v!=null){final p=v.split('|');setSheet(() { courseId=p[0]; batch=p[1]; });}}),
    TextField(controller:title,decoration:const InputDecoration(labelText:'Assignment title')),
    TextField(controller:instructions,maxLines:3,decoration:const InputDecoration(labelText:'Instructions (optional)')),
    ListTile(contentPadding:EdgeInsets.zero,title:Text('Deadline: '+deadline!.toLocal().toString()),trailing:const Icon(Icons.calendar_month),onTap:()async{final d=await showDatePicker(context:ctx,firstDate:DateTime.now(),lastDate:DateTime.now().add(const Duration(days:365)),initialDate:deadline!);if(d==null)return;final t=await showTimePicker(context:ctx,initialTime:TimeOfDay.fromDateTime(deadline!));if(t!=null)setSheet(()=>deadline=DateTime(d.year,d.month,d.day,t.hour,t.minute));}),
    OutlinedButton.icon(onPressed:()async{await _chooseFile();setSheet((){});},icon:const Icon(Icons.attach_file),label:Text(file?.name??'Attach PDF / DOC / DOCX / image (optional)')),
    const SizedBox(height:12),FilledButton(onPressed:saving?null:()async{Navigator.pop(ctx);await _create();},child:saving?const CircularProgressIndicator():const Text('Publish assignment'))
   ])))));
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Assignments & Work'),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh))]),floatingActionButton:FloatingActionButton.extended(onPressed:_newAssignment,icon:const Icon(Icons.add),label:const Text('New assignment')),body:loading?const Center(child:CircularProgressIndicator()):error!=null?Center(child:Text(error!)):RefreshIndicator(onRefresh:_load,child:items.isEmpty?const Center(child:Text('No assignments published yet')):ListView.builder(padding:const EdgeInsets.all(14),itemCount:items.length,itemBuilder:(c,i){final a=items[i];return Card(child:ListTile(onTap:()=>_showSubmissions(a),trailing:PopupMenuButton<String>(onSelected:(v){if(v=='delete')_deleteAssignment(a);},itemBuilder:(_)=>const [PopupMenuItem(value:'delete',child:Row(children:[Icon(Icons.delete_outline,color:Colors.red),SizedBox(width:8),Text('Delete assignment')]))]),leading:const CircleAvatar(child:Icon(Icons.assignment_outlined)),title:Text(a['title']??''),subtitle:Text(a['code'].toString()+' • Batch '+a['batch'].toString()+'\nDeadline: '+a['deadline'].toString()+'\nSubmissions: '+a['submissions'].toString()),isThreeLine:true));})));
}
