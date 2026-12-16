import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';

class ClubsScreen extends StatefulWidget {
  final String role;
  const ClubsScreen({super.key, required this.role});
  @override
  State<ClubsScreen> createState() => _ClubsScreenState();
}

class _ClubsScreenState extends State<ClubsScreen> {
  List<Map<String,dynamic>> _clubs = [];
  bool _loading = true;
  String? _error;
  bool get _admin => widget.role == 'admin';

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final result = await ApiClient.get('/clubs');
      final list = (result is Map ? result['clubs'] : null) as List? ?? [];
      if (!mounted) return;
      setState(() => _clubs = list.map((e) => Map<String,dynamic>.from(e as Map)).toList());
    } catch (e) { if (mounted) setState(() => _error = e.toString()); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _edit([Map<String,dynamic>? club]) async {
    final name = TextEditingController(text: club?['name']?.toString() ?? '');
    final category = TextEditingController(text: club?['category']?.toString() ?? 'Other');
    final advisor = TextEditingController(text: club?['faculty_advisor']?.toString() ?? '');
    final president = TextEditingController(text: club?['president']?.toString() ?? '');
    final description = TextEditingController(text: club?['description']?.toString() ?? '');
    final mission = TextEditingController(text: club?['mission']?.toString() ?? '');
    final email = TextEditingController(text: club?['contact_email']?.toString() ?? '');
    final phone = TextEditingController(text: club?['contact_phone']?.toString() ?? '');
    bool published = club?['is_published'] == true;
    final save = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx,setDialog) => AlertDialog(
      title: Text(club == null ? 'Add Club' : 'Edit Club'),
      content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final item in <(String,TextEditingController)>[('Club name',name),('Category',category),('Faculty advisor',advisor),('President',president),('Description',description),('Mission',mission),('Contact email',email),('Contact phone',phone)])
          Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller:item.$2, maxLines: item.$1 == 'Description' || item.$1 == 'Mission' ? 3 : 1, decoration: InputDecoration(labelText:item.$1,border:const OutlineInputBorder()))),
        SwitchListTile(value:published,onChanged:(v)=>setDialog(()=>published=v),title:const Text('Publish to students and teachers')),
      ]))),
      actions: [TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save'))],
    )));
    if (save == true) {
      final data = {'name':name.text.trim(),'category':category.text.trim(),'faculty_advisor':advisor.text.trim(),'president':president.text.trim(),'description':description.text.trim(),'mission':mission.text.trim(),'contact_email':email.text.trim(),'contact_phone':phone.text.trim(),'is_published':published};
      try {
        if (club == null) { await ApiClient.post('/clubs',body:data); } else { await ApiClient.put('/clubs/${club['id']}',body:data); }
        await _load();
      } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString()))); }
    }
    name.dispose();category.dispose();advisor.dispose();president.dispose();description.dispose();mission.dispose();email.dispose();phone.dispose();
  }

  Future<void> _delete(Map<String,dynamic> club) async {
    final yes = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Deactivate club?'),content:Text('Hide ${club['name']} from students?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Deactivate'))]));
    if (yes != true) return;
    try { await ApiClient.delete('/clubs/${club['id']}'); await _load(); }
    catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString()))); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Student Clubs'), actions:[if(_admin) IconButton(onPressed:()=>_edit(),icon:const Icon(Icons.add),tooltip:'Add club')]),
    body: _loading ? const Center(child:CircularProgressIndicator()) : _error != null
      ? Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(_error!,textAlign:TextAlign.center),const SizedBox(height:12),FilledButton(onPressed:_load,child:const Text('Retry'))]))
      : RefreshIndicator(onRefresh:_load,child:_clubs.isEmpty ? const ListView(children:[SizedBox(height:160),Center(child:Text('No clubs published yet'))]) : ListView.builder(padding:const EdgeInsets.all(12),itemCount:_clubs.length,itemBuilder:(ctx,i){
        final c=_clubs[i]; final events=c['events'] as List? ?? [];
        return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[const CircleAvatar(child:Icon(Icons.groups_outlined)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(c['name']?.toString() ?? '',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),Text(c['category']?.toString() ?? 'Other',style:Theme.of(context).textTheme.bodySmall)])),if(_admin) IconButton(onPressed:()=>_edit(c),icon:const Icon(Icons.edit_outlined)),if(_admin) IconButton(onPressed:()=>_delete(c),icon:const Icon(Icons.delete_outline))]),
          if((c['description']??'').toString().isNotEmpty) Padding(padding:const EdgeInsets.only(top:10),child:Text(c['description'].toString())),
          const Divider(),Text('Faculty Advisor: ${c['faculty_advisor']?.toString().isNotEmpty == true ? c['faculty_advisor'] : 'Not assigned'}'),Text('President: ${c['president']?.toString().isNotEmpty == true ? c['president'] : 'Not assigned'}'),
          if(events.isNotEmpty) ...[const SizedBox(height:8),Text('Upcoming events',style:Theme.of(context).textTheme.titleSmall),for(final e in events) ListTile(dense:true,contentPadding:EdgeInsets.zero,title:Text(e['title']?.toString() ?? ''),subtitle:Text(e['event_date']?.toString() ?? 'Date not set'))]
        ])));
      })),
  );
}
