import 'dart:io';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'api_client.dart';

double _num(dynamic v) => v is num ? v.toDouble() : 0.0;
int _int(dynamic v) => v is num ? v.toInt() : 0;

/// 256 -> "256", 85.333 -> "85.33", 27.5 -> "27.5"
String fmtMark(double v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  final s = v.toStringAsFixed(2);
  return s.endsWith('0') ? s.substring(0, s.length - 1) : s;
}

class AttendanceInfo {
  final int held;
  final int present;
  final double percent;
  final double marks; // out of 30

  const AttendanceInfo({
    required this.held,
    required this.present,
    required this.percent,
    required this.marks,
  });

  factory AttendanceInfo.fromJson(Map<String, dynamic> j) => AttendanceInfo(
        held: _int(j['held']),
        present: _int(j['present']),
        percent: _num(j['percent']),
        marks: _num(j['marks']),
      );
}

class CourseResult {
  final String code;
  final String title;
  final double credit;
  final String courseType;
  final Map<String, dynamic> sessionalComponents;
  final double ctBest3; // out of 60
  final AttendanceInfo attendance; // marks out of 30
  final double partA; // out of 105
  final double partB; // out of 105
  final double total300;
  final double score100;
  final String grade;
  final double gradePoint;

  const CourseResult({
    required this.code,
    required this.title,
    required this.credit,
    required this.courseType,
    required this.sessionalComponents,
    required this.ctBest3,
    required this.attendance,
    required this.partA,
    required this.partB,
    required this.total300,
    required this.score100,
    required this.grade,
    required this.gradePoint,
  });

  factory CourseResult.fromJson(Map<String, dynamic> j) {
    final marks = Map<String, dynamic>.from(j['marks'] as Map);
    final courseType = (j['course_type'] ?? 'theory').toString();
    final sessional = courseType == 'sessional';
    final attendanceJson = marks['attendance'] is Map
        ? Map<String, dynamic>.from(marks['attendance'] as Map)
        : <String, dynamic>{};
    return CourseResult(
      code: j['code'].toString(),
      title: j['title'].toString(),
      credit: _num(j['credit']),
      courseType: courseType,
      sessionalComponents: sessional && marks['components'] is Map
          ? Map<String, dynamic>.from(marks['components'] as Map)
          : const <String, dynamic>{},
      ctBest3: _num(marks['ct_best3']),
      attendance: AttendanceInfo.fromJson(attendanceJson),
      partA: _num(marks['part_a']),
      partB: _num(marks['part_b']),
      total300: _num(j['total_300']),
      score100: _num(j['score_100']),
      grade: j['grade'].toString(),
      gradePoint: _num(j['grade_point']),
    );
  }
}

class SemesterResult {
  final int semesterNo;
  final String label; // 1Y1S, 1Y2S ...
  final bool complete; // every course of the semester is published
  final List<CourseResult> courses;
  final double gpa;
  final double creditsEarned;
  final double cgpaToDate;
  final double creditsEarnedToDate;
  final bool belowGoodStanding;

  const SemesterResult({
    required this.semesterNo,
    required this.label,
    required this.complete,
    required this.courses,
    required this.gpa,
    required this.creditsEarned,
    required this.cgpaToDate,
    required this.creditsEarnedToDate,
    required this.belowGoodStanding,
  });

  factory SemesterResult.fromJson(Map<String, dynamic> j) => SemesterResult(
        semesterNo: _int(j['semester_no']),
        label: j['label'].toString(),
        complete: j['complete'] == true,
        courses: (j['courses'] as List)
            .map((e) => CourseResult.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        gpa: _num(j['gpa']),
        creditsEarned: _num(j['credits_earned']),
        cgpaToDate: _num(j['cgpa_to_date']),
        creditsEarnedToDate: _num(j['credits_earned_to_date']),
        belowGoodStanding: j['below_good_standing'] == true,
      );
}

class ResultsSummary {
  final List<SemesterResult> semesters;
  final double cgpa;
  final double creditsEarned;
  final bool belowGoodStanding;

  const ResultsSummary({
    required this.semesters,
    required this.cgpa,
    required this.creditsEarned,
    required this.belowGoodStanding,
  });

  factory ResultsSummary.fromJson(Map<String, dynamic> j) => ResultsSummary(
        semesters: (j['semesters'] as List)
            .map((e) => SemesterResult.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        cgpa: _num(j['cgpa']),
        creditsEarned: _num(j['credits_earned']),
        belowGoodStanding: j['below_good_standing'] == true,
      );
}

class ResultsService {
  /// The logged-in student's own published results (the server decides who that is from the token).
  static Future<ResultsSummary> load() async {
    final data = await ApiClient.get('/me/results');
    if (data is! Map) throw ApiException('Unexpected response from server.');
    try {
      return ResultsSummary.fromJson(Map<String, dynamic>.from(data));
    } catch (_) {
      throw ApiException('Could not read the results from the server.');
    }
  }

  /// Downloads the semester marksheet PDF, keeps a copy on the phone (works offline later) and opens it.
  static Future<void> downloadAndOpenMarksheet(int semesterNo) async {
    final bytes = await ApiClient.getBytes('/me/marksheet/$semesterNo');
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/marksheet_sem$semesterNo.pdf');
    await file.writeAsBytes(bytes, flush: true);
    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done) {
      throw ApiException(
          'Marksheet saved, but no PDF app could open it. Install a PDF viewer.');
    }
  }
}
