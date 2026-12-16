import 'api_client.dart';
class CrAnnouncement {
 final String id,title,body,status,authorName,authorId; final String? batch,section; final DateTime? createdAt; final bool canEdit;
 const CrAnnouncement({required this.id,required this.title,required this.body,required this.status,required this.authorName,required this.authorId,this.batch,this.section,this.createdAt,this.canEdit=false});
 factory CrAnnouncement.fromJson(Map<String,dynamic> j)=>CrAnnouncement(id:j['id'].toString(),title:j['title']?.toString()??'',body:j['body']?.toString()??'',status:j['status']?.toString()??'published',authorName:j['author_name']?.toString()??'CR Representative',authorId:j['author_id']?.toString()??'',batch:j['batch']?.toString(),section:j['section']?.toString(),createdAt:DateTime.tryParse((j['created_at']??'').toString()),canEdit:j['can_edit']==true);
}
class CrRepresentative {
 final String id,loginId,name,batch,departmentName; final bool active;
 const CrRepresentative({required this.id,required this.loginId,required this.name,required this.batch,required this.departmentName,required this.active});
 factory CrRepresentative.fromJson(Map<String,dynamic> j)=>CrRepresentative(id:j['id'].toString(),loginId:j['login_id']?.toString()??'',name:j['name']?.toString()??'',batch:j['batch']?.toString()??'',departmentName:j['department_name']?.toString()??'',active:j['is_active']==true);
}
class CrAnnouncementsService {
 static Future<Map<String,dynamic>> load() async {final d=await ApiClient.get('/cr-announcements');if(d is! Map||d['announcements'] is! List)throw ApiException('Unexpected CR announcements response.');return {'canPost':d['can_post']==true,'items':(d['announcements'] as List).map((e)=>CrAnnouncement.fromJson(Map<String,dynamic>.from(e as Map))).toList()};}
 static Future<void> submit({required String title,required String body}) async {await ApiClient.post('/cr-announcements',body:{'title':title,'body':body});}
 static Future<void> update(String id,{required String title,required String body}) async {await ApiClient.put('/cr-announcements/$id',body:{'title':title,'body':body});}\n static Future<void> review(String id,String status) async {await ApiClient.put('/cr-announcements/$id/review',body:{'status':status});}
 static Future<void> delete(String id) async {await ApiClient.delete('/cr-announcements/$id');}
 static Future<List<CrRepresentative>> representatives() async {final d=await ApiClient.get('/cr-announcements/representatives');return (d['representatives'] as List).map((e)=>CrRepresentative.fromJson(Map<String,dynamic>.from(e as Map))).toList();}
 static Future<void> appoint(String loginId) async {await ApiClient.post('/cr-announcements/representatives',body:{'login_id':loginId});}
 static Future<void> removeRepresentative(String id) async {await ApiClient.delete('/cr-announcements/representatives/$id');}
}