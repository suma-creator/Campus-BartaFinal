import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../theme/app_colors.dart';

class AdminSessionalAssignmentsScreen extends StatefulWidget {
  const AdminSessionalAssignmentsScreen({super.key});
  @override State<AdminSessionalAssignmentsScreen> createState() => _AdminSessionalAssignmentsScreenState();
}

class _AdminSessionalAssignmentsScreenState extends State<AdminSessionalAssignmentsScreen> {
  static const components = <String, String>{
    'lab_test':'Lab Test', 'presentation':'Presentation', 'attendance':'Attendance',
    'lab_quiz':'Lab Quiz', 'lab_final':'Lab Final', 'viva':'Viva',
  };
  static const alternatives = <String, String>{
    'assignment': 'Assignment', 'lab_report': 'Lab Report',
  };
  String _electiveComponent = 'assignment';
  List<Map<String,dynamic>> _courses=[], _teachers=[], _existing=[];
  String? _courseId; final _batch = TextEditingController();
  final Map<String,String?> _selected = {};
  bool _loading=true, _saving=false; String? _error;
  @override void initState(){super.initState(); for(final k in [...components.keys, ...alternatives.keys]){_selected[k]=null;} _load();}
  @override void dispose(){_batch.dispose();super.dispose();}

  Future<void> _load() async {
    setState((){_loading=true;_error=null;});
    try {
      final d=await ApiClient.get('/admin/departments');
      if(d is! Map || d['departments'] is! List || (d['departments'] as List).isEmpty) throw ApiException('Department পাওয়া যায়নি।');
      final dept=Map<String,dynamic>.from((d['departments'] as List).first as Map);
      final responses=await Future.wait([ApiClient.get('/admin/courses?department_id=${dept['id']}'),ApiClient.get('/admin/users/teachers?department_id=${dept['id']}'),ApiClient.get('/admin/component-assignments')]);
      final courseData=responses[0], teacherData=responses[1], assignmentData=responses[2];
      if(courseData is! Map || teacherData is! Map || assignmentData is! Map) throw ApiException('Server response সঠিক নয়।');
      _courses=(courseData['courses'] as List).map((e)=>Map<String,dynamic>.from(e as Map)).where((c)=>c['course_type']=='sessional' && c['is_active']!=false).toList();
      _teachers=(teacherData['teachers'] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
      _existing=(assignmentData['assignments'] as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList();
      if(!_courses.any((c)=>c['id'].toString()==_courseId)) _courseId=_courses.isEmpty?null:_courses.first['id'].toString();
      _loadExistingSelection();
    } catch(e){_error=e.toString();} finally{if(mounted)setState(()=>_loading=false);}
  }
  void _loadExistingSelection(){
    final courseMatches=_courses.where((c)=>c['id'].toString()==_courseId).toList();
    final course=courseMatches.isEmpty?null:courseMatches.first;
    if(course==null || _batch.text.trim().isEmpty){for(final k in [...components.keys, ...alternatives.keys]){_selected[k]=null;}return;}
    for(final k in [...components.keys, ...alternatives.keys]){
      final matches=_existing.where((a)=>a['course_id'].toString()==_courseId && a['batch'].toString()==_batch.text.trim() && a['component_key']==k).toList();
      _selected[k]=matches.isEmpty?null:matches.first['teacher_id']?.toString();
    }
    _electiveComponent = _selected['lab_report'] != null ? 'lab_report' : 'assignment';
  }
  Future<void> _save() async {
    if(_courseId==null || _batch.text.trim().isEmpty){_show('Course এবং Batch নির্বাচন/লিখুন।');return;}
    if(_teachers.isEmpty){_show('Active teacher পাওয়া যায়নি।');return;}
    final missing=components.keys.where((k)=>_selected[k]==null).toList();
    if(missing.isNotEmpty || _selected[_electiveComponent]==null){_show('ছয়টি required component এবং Assignment অথবা Lab Report-এর teacher নির্বাচন করুন।');return;}
    setState(()=>_saving=true);
    try {
      final keys=[...components.keys, _electiveComponent];
      await ApiClient.post('/admin/component-assignments',body:{'course_id':_courseId,'batch':_batch.text.trim(),'assignments':keys.map((k)=>{'component_key':k,'teacher_id':_selected[k]}).toList()});
      if(!mounted)return; _show('Sessional component assignments সংরক্ষণ হয়েছে।'); await _load();
    }catch(e){if(mounted)_show(e.toString());}finally{if(mounted)setState(()=>_saving=false);}
  }
  void _show(String s)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Sessional Component Assignment'),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh))]),
    body:_loading?const Center(child:CircularProgressIndicator()):RefreshIndicator(onRefresh:_load,child:ListView(padding:const EdgeInsets.all(16),children:[
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text('প্রতিটি Sessional course-এর ছয়টি required component এবং Assignment অথবা Lab Report—যেকোনো একটির জন্য শিক্ষক নির্বাচন করুন। একই শিক্ষক একাধিক component পেতে পারেন।',style:Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height:14),
        DropdownButtonFormField<String>(value:_courseId,isExpanded:true,decoration:const InputDecoration(labelText:'Sessional Course',border:OutlineInputBorder()),items:_courses.map((c)=>DropdownMenuItem(value:c['id'].toString(),child:Text('${c['code']} • ${c['title']}',overflow:TextOverflow.ellipsis))).toList(),onChanged:(v){setState((){_courseId=v;_loadExistingSelection();});}),
        const SizedBox(height:12),
        TextField(controller:_batch,decoration:const InputDecoration(labelText:'Batch / Session (e.g. 2023-24)',border:OutlineInputBorder()),onChanged:(_)=>setState(_loadExistingSelection)),
      ]))),
      const SizedBox(height:12),
      if(_courses.isEmpty) const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('কোনো active Sessional course পাওয়া যায়নি। Course Management থেকে আগে Sessional course তৈরি করুন।'))),
      if(_teachers.isEmpty) const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Active teacher account পাওয়া যায়নি।'))),
      for(final entry in components.entries) Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(entry.value,style:const TextStyle(fontWeight:FontWeight.w700)),
        const SizedBox(height:8),
        DropdownButtonFormField<String>(value:_selected[entry.key],isExpanded:true,decoration:const InputDecoration(labelText:'Assigned teacher',border:OutlineInputBorder()),items:_teachers.map((t)=>DropdownMenuItem(value:t['id'].toString(),child:Text('${t['name']} • ${t['login_id']}',overflow:TextOverflow.ellipsis))).toList(),onChanged:(v)=>setState(()=>_selected[entry.key]=v)),
      ]))),
      Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Choose one optional component',style:TextStyle(fontWeight:FontWeight.w700)),
        const SizedBox(height:8),
        DropdownButtonFormField<String>(
          value:_electiveComponent,
          decoration:const InputDecoration(labelText:'Component (one only)',border:OutlineInputBorder()),
          items:alternatives.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),
          onChanged:(v)=>setState(()=>_electiveComponent=v??'assignment'),
        ),
        const SizedBox(height:8),
        DropdownButtonFormField<String>(
          value:_selected[_electiveComponent],isExpanded:true,
          decoration:InputDecoration(labelText:'${alternatives[_electiveComponent]} teacher',border:const OutlineInputBorder()),
          items:_teachers.map((t)=>DropdownMenuItem(value:t['id'].toString(),child:Text('${t['name']} • ${t['login_id']}',overflow:TextOverflow.ellipsis))).toList(),
          onChanged:(v)=>setState(()=>_selected[_electiveComponent]=v),
        ),
      ]))),
      if(_error!=null) Padding(padding:const EdgeInsets.all(8),child:Text(_error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),
      const SizedBox(height:8),
      FilledButton.icon(onPressed:_saving||_courses.isEmpty||_teachers.isEmpty?null:_save,icon:_saving?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.save_outlined),label:Text(_saving?'Saving...':'Save 7 assignments (300 marks)')),
      const SizedBox(height:8),
      Text('নোট: marks entry শুরু হয়ে গেলে বা কোনো component submit হলে backend assignment পরিবর্তন করতে দেবে না।',style:Theme.of(context).textTheme.bodySmall?.copyWith(color:AppColors.gray)),
    ])),
  );
}