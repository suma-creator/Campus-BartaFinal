import 'package:flutter/material.dart';
import '../services/api_client.dart';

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
    final description = TextEditingController(text: club?['description']?.toString() ?? '');
    final mission = TextEditingController(text: club?['mission']?.toString() ?? '');
    final email = TextEditingController(text: club?['contact_email']?.toString() ?? '');
    final phone = TextEditingController(text: club?['contact_phone']?.toString() ?? '');
    final howToJoin = TextEditingController(text: club?['how_to_join']?.toString() ?? '');
    bool published = club?['is_published'] == true;
    final save = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx,setDialog) => AlertDialog(
      title: Text(club == null ? 'Add Club' : 'Edit Club'),
      content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final item in <(String,TextEditingController)>[('Club name',name),('Category',category),('Description',description),('Mission',mission),('Contact email',email),('Contact phone',phone),('How to join',howToJoin)])
          Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller:item.$2, maxLines: item.$1 == 'Description' || item.$1 == 'Mission' ? 3 : 1, decoration: InputDecoration(labelText:item.$1,border:const OutlineInputBorder()))),
        SwitchListTile(value:published,onChanged:(v)=>setDialog(()=>published=v),title:const Text('Publish to students and teachers')),
      ]))),
      actions: [TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Save'))],
    )));
    if (save == true) {
      final data = {'name':name.text.trim(),'category':category.text.trim(),'description':description.text.trim(),'mission':mission.text.trim(),'contact_email':email.text.trim(),'contact_phone':phone.text.trim(),'how_to_join':howToJoin.text.trim(),'is_published':published};
      try {
        if (club == null) { await ApiClient.post('/clubs',body:data); } else { await ApiClient.put('/clubs/${club['id']}',body:data); }
        await _load();
      } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString()))); }
    }
    name.dispose();category.dispose();description.dispose();mission.dispose();email.dispose();phone.dispose();howToJoin.dispose();
  }

  Future<void> _viewMembers(Map<String, dynamic> club) async {
    try {
      final response = await ApiClient.get('/clubs/${club['id']}/members');
      final members = (response is Map ? response['members'] : null) as List? ?? [];
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * .72,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Expanded(child: Text('${club['name']} members', style: Theme.of(ctx).textTheme.titleLarge)),
                  Text('${members.length}'),
                ]),
              ),
              const Divider(height: 1),
              Expanded(child: members.isEmpty
                ? const Center(child: Text('No active members yet.'))
                : ListView.builder(
                    itemCount: members.length,
                    itemBuilder: (_, index) {
                      final member = Map<String, dynamic>.from(members[index] as Map);
                      final batch = member['batch']?.toString() ?? '';
                      final section = member['section']?.toString() ?? '';
                      final group = [batch, section].where((v) => v.isNotEmpty).join(' • ');
                      return ListTile(
                        leading: CircleAvatar(child: Text((member['name']?.toString().isNotEmpty ?? false) ? member['name'].toString()[0] : '?')),
                        title: Text(member['name']?.toString() ?? 'Student'),
                        subtitle: Text(group.isEmpty ? (member['login_id']?.toString() ?? '') : group),
                      );
                    },
                  )),
            ]),
          ),
        ),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _toggleMembership(Map<String,dynamic> club) async {
    final id = club['id'].toString();
    try {
      if (club['is_member'] == true) {
        await ApiClient.delete('/clubs/$id/membership');
      } else {
        await ApiClient.post('/clubs/$id/join');
      }
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(club['is_member'] == true ? 'You left the club.' : 'You joined the club.')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _addEvent(Map<String,dynamic> club, [Map<String,dynamic>? existing]) async {
    final title = TextEditingController(text: existing?['title']?.toString() ?? '');
    final description = TextEditingController(text: existing?['description']?.toString() ?? '');
    final location = TextEditingController(text: existing?['location']?.toString() ?? '');
    DateTime? date = DateTime.tryParse(existing?['event_date']?.toString() ?? '')?.toLocal();
    TimeOfDay? time = date == null ? null : TimeOfDay.fromDateTime(date);
    bool published = existing?['is_published'] != false;
    final save = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        title: Text('${existing == null ? 'Add' : 'Edit'} event • ${club['name']}'),
        content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: 'Event title *')),
          TextField(controller: description, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          TextField(controller: location, decoration: const InputDecoration(labelText: 'Location')),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await showDatePicker(context: ctx, initialDate: DateTime.now(), firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 730)));
              if (picked != null) setDialog(() => date = picked);
            },
            icon: const Icon(Icons.calendar_month),
            label: Text(date == null ? 'Choose event date' : '${date!.day}/${date!.month}/${date!.year}'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              final picked = await showTimePicker(context: ctx, initialTime: time ?? TimeOfDay.now());
              if (picked != null) setDialog(() => time = picked);
            },
            icon: const Icon(Icons.access_time),
            label: Text(time == null ? 'Choose event time' : time!.format(ctx)),
          ),
          SwitchListTile(value: published, onChanged: (v) => setDialog(() => published = v), title: const Text('Publish event')),
        ]))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(existing == null ? 'Save event' : 'Update event')),
        ],
      ),
    ));
    if (save == true) {
      if (title.text.trim().isEmpty) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Event title is required.')));
      } else {
        try {
          final eventDate = date == null ? null : DateTime(date!.year,date!.month,date!.day,time?.hour ?? 0,time?.minute ?? 0).toUtc().toIso8601String();
          final payload = {
            'title': title.text.trim(),
            'description': description.text.trim(),
            'location': location.text.trim(),
            'event_date': eventDate,
            'is_published': published,
          };
          if (existing == null) {
            await ApiClient.post('/clubs/${club['id']}/events', body: payload);
          } else {
            await ApiClient.put('/clubs/${club['id']}/events/${existing['id']}', body: payload);
          }
          await _load();
        } catch (e) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
        }
      }
    }
    title.dispose(); description.dispose(); location.dispose();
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
      : RefreshIndicator(onRefresh:_load,child:_clubs.isEmpty ? ListView(children:[const SizedBox(height:160),const Center(child:Text('No clubs published yet'))]) : ListView.builder(padding:const EdgeInsets.all(12),itemCount:_clubs.length,itemBuilder:(ctx,i){
        final c=_clubs[i]; final events=c['events'] as List? ?? [];
        return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[const CircleAvatar(child:Icon(Icons.groups_outlined)),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(c['name']?.toString() ?? '',style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold)),Text(c['category']?.toString() ?? 'Other',style:Theme.of(context).textTheme.bodySmall)])),if(_admin) IconButton(onPressed:()=>_edit(c),icon:const Icon(Icons.edit_outlined)),if(_admin) IconButton(onPressed:()=>_delete(c),icon:const Icon(Icons.delete_outline))]),
          if((c['description']??'').toString().isNotEmpty) Padding(padding:const EdgeInsets.only(top:10),child:Text(c['description'].toString())),
          if((c['mission']??'').toString().isNotEmpty) Padding(padding:const EdgeInsets.only(top:8),child:Text('Mission: ${c['mission']}')),
          if((c['how_to_join']??'').toString().isNotEmpty) Padding(padding:const EdgeInsets.only(top:8),child:Text('How to join: ${c['how_to_join']}')),
          Padding(padding:const EdgeInsets.only(top:8),child:Row(children:[
            Icon(Icons.people_outline,size:18,color:Theme.of(context).colorScheme.primary),
            const SizedBox(width:6),
            Text('${c['member_count']??0} members'),
            if(_admin) TextButton(onPressed:()=>_viewMembers(c), child:const Text('View members')),
            const Spacer(),
            if(!_admin) OutlinedButton.icon(onPressed:()=>_toggleMembership(c),icon:Icon(c['is_member']==true?Icons.logout:Icons.group_add),label:Text(c['is_member']==true?'Leave club':'Join club')),
            if(_admin) FilledButton.tonalIcon(onPressed:()=>_addEvent(c),icon:const Icon(Icons.event_available),label:const Text('Add event')),
          ])),
          const Divider(),
          if(events.isNotEmpty) ...[
            const SizedBox(height:12),
            Row(children:[Icon(Icons.event_available,color:Theme.of(context).colorScheme.primary),const SizedBox(width:8),Text('Upcoming events',style:Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight:FontWeight.bold))]),
            const SizedBox(height:8),
            for(final e in events) Container(
              width:double.infinity,margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(12),
              decoration:BoxDecoration(color:Theme.of(context).colorScheme.secondaryContainer.withValues(alpha:.45),borderRadius:BorderRadius.circular(14),border:Border.all(color:Theme.of(context).colorScheme.outlineVariant)),
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Row(children:[Expanded(child:Text(e['title']?.toString()??'',style:const TextStyle(fontWeight:FontWeight.bold))),if(_admin)PopupMenuButton<String>(onSelected:(v)async{if(v=='edit')await _addEvent(c,Map<String,dynamic>.from(e));if(v=='delete'){await ApiClient.delete('/clubs/${c['id']}/events/${e['id']}');await _load();}},itemBuilder:(_)=>const [PopupMenuItem(value:'edit',child:Text('Edit event')),PopupMenuItem(value:'delete',child:Text('Delete event'))])]),
                if((e['description']??'').toString().isNotEmpty)Text(e['description'].toString()),
                const SizedBox(height:6),
                Wrap(spacing:12,runSpacing:4,children:[
                  Text(e['event_date']==null?'Date not set':DateTime.parse(e['event_date'].toString()).toLocal().toString().substring(0,16),style:Theme.of(context).textTheme.bodySmall),
                  if((e['location']??'').toString().isNotEmpty)Text(e['location'].toString(),style:Theme.of(context).textTheme.bodySmall),
                ]),
              ]),
            )
          ]
        ])));
      })),
  );
}
