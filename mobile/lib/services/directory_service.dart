import 'api_client.dart';

class Department {
  final String id;
  final String name;
  final String code;

  Department({required this.id, required this.name, required this.code});

  factory Department.fromJson(Map<String, dynamic> j) =>
      Department(id: j['id'].toString(), name: j['name'], code: j['code']);
}

class Faculty {
  final String id;
  final String name;
  final String designation;
  final String? email;
  final String? phone;
  final String? room;
  final String departmentName;
  final String departmentCode;

  Faculty({
    required this.id,
    required this.name,
    required this.designation,
    this.email,
    this.phone,
    this.room,
    required this.departmentName,
    required this.departmentCode,
  });

  factory Faculty.fromJson(Map<String, dynamic> j) => Faculty(
        id: j['id'].toString(),
        name: j['name'],
        designation: j['designation'],
        email: j['email'],
        phone: j['phone'],
        room: j['room'],
        departmentName: j['department_name'],
        departmentCode: j['department_code'],
      );
}

class DirectoryService {
  static Future<List<dynamic>> _get(String path) async {
    final data = await ApiClient.get(path);
    if (data is! List) {
      throw ApiException('Unexpected response from server.');
    }
    return data;
  }

  static Future<List<Department>> departments() async {
    final data = await _get('/directory/departments');
    return data.map((e) => Department.fromJson(e)).toList();
  }

  static Future<List<Faculty>> faculty({String? departmentId, String? search}) async {
    final params = <String>[];
    if (departmentId != null) params.add('department_id=$departmentId');
    if (search != null && search.isNotEmpty) {
      params.add('search=${Uri.encodeQueryComponent(search)}');
    }
    final query = params.isEmpty ? '' : '?${params.join('&')}';
    final data = await _get('/directory/faculty$query');
    return data.map((e) => Faculty.fromJson(e)).toList();
  }

  static Future<void> createFaculty({
    required String name,
    required String designation,
    required String departmentId,
    String? email,
    String? phone,
    String? room,
  }) async {
    await ApiClient.post('/directory/faculty', body: {
      'name': name,
      'designation': designation,
      'department_id': departmentId,
      'email': email,
      'phone': phone,
      'room': room,
    });
  }

  static Future<void> updateFaculty({
    required String id,
    required String name,
    required String designation,
    required String departmentId,
    String? email,
    String? phone,
    String? room,
  }) async {
    await ApiClient.put('/directory/faculty/$id', body: {
      'name': name,
      'designation': designation,
      'department_id': departmentId,
      'email': email,
      'phone': phone,
      'room': room,
    });
  }

  static Future<void> deleteFaculty(String id) async {
    await ApiClient.delete('/directory/faculty/$id');
  }
}