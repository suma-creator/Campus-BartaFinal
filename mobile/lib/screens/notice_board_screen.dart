import 'package:flutter/material.dart';
import '../services/notice_service.dart';
import '../theme/app_colors.dart';
class NoticeBoardScreen extends StatefulWidget {
 final bool isAdmin;
 const NoticeBoardScreen({super.key,required this.isAdmin});
 @override State<NoticeBoardScreen> createState()=>_NoticeBoardScreenState();
}
class _NoticeBoardScreenState extends State<NoticeBoardScreen>{
 final _search=TextEditingController(); String _category='all'; bool _loading=true; String? _error; List<CampusNotice> _items=[];
 @override void initState(){super.initState();_load();}
 @override void dispose(){_search.dispose();super.dispose();}
 String _name(String v)=>switch(v){'academic'=>'Academic','exam'=>'Exam','admission'=>'Admission','general'=>'General',_=>'All'};
 Future<void> _load() async {setState(() { _loading = true; _error = null; });try{final v=await NoticeService.list(category:_category,search:_search.text.trim());if(mounted)setState(()=>_items=v);}catch(e){if(mounted)setState(()=>_error=e.toString());}finally{if(mounted)setState(()=>_loading=false);}}
 Future<void> _compose([CampusNotice? n]) async {
  final title=TextEditingController(text:n?.title??''),body=TextEditingController(text:n?.body??'');String cat=n?.category??'general';bool pin=n?.isPinned??false;
  final ok=await showDialog<bool>(context:context,builder:(c)=>StatefulBuilder(builder:(c,sd)=>AlertDialog(
   title:Text(n==null?'Create notice':'Edit notice'),
   content:SizedBox(width:440,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
    TextField(controller:title,maxLength:200,decoration:const InputDecoration(labelText:'Title')),
    DropdownButtonFormField<String>(value:cat,decoration:const InputDecoration(labelText:'Category'),items:['academic','exam','admission','general'].map((v)=>DropdownMenuItem(value:v,child:Text(_name(v)))).toList(),onChanged:(v)=>sd(()=>cat=v??'general')),
    TextField(controller:body,minLines:5,maxLines:9,maxLength:12000,decoration:const InputDecoration(labelText:'Notice details')),
    SwitchListTile(title:const Text('Pin notice'),value:pin,onChanged:(v)=>sd(()=>pin=v)),
   ]))),
   actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Publish'))])));
  if(ok==true){try{await NoticeService.save(id:n?.id,title:title.text,body:body.text,category:cat,pinned:pin);await _load();}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}
  title.dispose();body.dispose();
 }
 Future<void> _delete(CampusNotice n) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Delete notice?'),
      content: Text('“${n.title}” will be permanently removed from the Notice Board.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
          onPressed: () => Navigator.pop(c, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (yes != true || !mounted) return;
  try {
    await NoticeService.delete(n.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Notice deleted successfully')),
    );
    await _load();
  } catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not delete notice: $e')),
    );
  }
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('Notice Board'),actions:[IconButton(onPressed:_load,icon:const Icon(Icons.refresh))]),
  floatingActionButton:widget.isAdmin?FloatingActionButton.extended(onPressed:()=>_compose(),icon:const Icon(Icons.add),label:const Text('New notice')):null,
  body:Column(children:[
   Padding(padding:const EdgeInsets.all(14),child:TextField(controller:_search,onSubmitted:(_)=>_load(),decoration:InputDecoration(hintText:'Search notices',prefixIcon:const Icon(Icons.search),suffixIcon:IconButton(onPressed:_load,icon:const Icon(Icons.search)),border:const OutlineInputBorder()))),
   SizedBox(height:48,child:ListView(scrollDirection:Axis.horizontal,children:['all','academic','exam','admission','general'].map((v)=>Padding(padding:const EdgeInsets.symmetric(horizontal:4),child:ChoiceChip(label:Text(_name(v)),selected:_category==v,onSelected:(_){setState(()=>_category=v);_load();}))).toList())),
   Expanded(child:_loading?const Center(child:CircularProgressIndicator()):_error!=null?Center(child:Text(_error!)):_items.isEmpty?const Center(child:Text('No notices found')):RefreshIndicator(onRefresh:_load,child:ListView.separated(padding:const EdgeInsets.all(14),itemCount:_items.length,separatorBuilder:(_,__)=>const SizedBox(height:9),itemBuilder:(c,i){final n=_items[i];return Card(child:InkWell(onTap:()=>showDialog(context:context,builder:(d)=>AlertDialog(title:Text(n.title),content:SingleChildScrollView(child:Text(n.body)),actions:[TextButton(onPressed:()=>Navigator.pop(d),child:const Text('Close'))])),child:Padding(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Expanded(child:Text(n.title,style:Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight:FontWeight.bold))),if(n.isPinned)const Icon(Icons.push_pin,color:AppColors.primary)]),
    const SizedBox(height:6),Row(children:[Chip(label:Text(_name(n.category))),Text(n.publishedAt==null?'':n.publishedAt!.day.toString()+'/'+n.publishedAt!.month.toString()+'/'+n.publishedAt!.year.toString())]),
    Text(n.body,maxLines:3,overflow:TextOverflow.ellipsis),
    if(widget.isAdmin)Align(alignment:Alignment.centerRight,child:Wrap(children:[IconButton(onPressed:()=>_compose(n),icon:const Icon(Icons.edit_outlined)),IconButton(onPressed:()=>_delete(n),icon:const Icon(Icons.delete_outline))]))
   ]))));}))),
  ]));
}
