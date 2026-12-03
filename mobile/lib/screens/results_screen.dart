import 'package:flutter/material.dart';
import '../services/results_service.dart';
import '../services/app_localizations.dart';
import '../theme/app_colors.dart';
import '../widgets/grade_chip.dart';
import 'course_result_screen.dart';
import 'gpa_history_screen.dart';

/// "My Results": CGPA, semester picker, course list, marksheet download.
class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  AppLocalizations get strings => AppLocalizations.of(context);

  ResultsSummary? _data;
  bool _loading = true;
  String? _error;
  int? _selected; // semester_no
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ResultsService.load();
      if (!mounted) return;
      setState(() {
        _data = data;
        final exists = data.semesters.any((s) => s.semesterNo == _selected);
        if (!exists) {
          _selected =
              data.semesters.isEmpty ? null : data.semesters.last.semesterNo;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _download(SemesterResult s) async {
    setState(() => _downloading = true);
    try {
      await ResultsService.downloadAndOpenMarksheet(s.semesterNo);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final strings = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.translate('My Results')),
        actions: [
          if (data != null && data.semesters.isNotEmpty)
            IconButton(
              tooltip: strings.translate('GPA history'),
              icon: const Icon(Icons.show_chart),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => GpaHistoryScreen(data: data)),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(onRefresh: _load, child: _buildBody()),
    );
  }

  Widget _buildBody() {
    final theme = Theme.of(context);
    if (_loading && _data == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 200),
          Center(child: CircularProgressIndicator()),
        ],
      );
    }
    if (_error != null && _data == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80),
          Text(_error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.error)),
          const SizedBox(height: 12),
          Center(
            child: ElevatedButton(
                onPressed: _load, child: Text(strings.retry)),
          ),
        ],
      );
    }
    final data = _data!;
    if (data.semesters.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 80),
          Icon(Icons.assessment_outlined,
              size: 56, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(strings.translate('No published results yet.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(strings.translate('Results appear here after the Controller of Examination publishes them.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        ],
      );
    }

    final semester =
        data.semesters.firstWhere((s) => s.semesterNo == _selected);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        _SummaryCard(data: data),
        const SizedBox(height: 16),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final s in data.semesters)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(s.label),
                    selected: s.semesterNo == _selected,
                    onSelected: (_) => setState(() => _selected = s.semesterNo),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _SemesterHeader(semester: semester),
        const SizedBox(height: 4),
        for (final c in semester.courses)
          Card(
            child: ListTile(
              title: Text('${c.code}  •  ${c.title}',
                  maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                  '${fmtMark(c.credit)} credits  •  ${c.score100.toStringAsFixed(2)} / 100'),
              trailing: GradeChip(grade: c.grade, gradePoint: c.gradePoint),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => CourseResultScreen(course: c)),
              ),
            ),
          ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: (!semester.complete || _downloading)
              ? null
              : () => _download(semester),
          icon: _downloading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.picture_as_pdf),
          label: Text(AppLocalizations.of(context).translate('Download marksheet (PDF)')),
        ),
        if (!semester.complete)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              AppLocalizations.of(context).translate('The marksheet is available once every course of this semester is published.'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant, fontSize: 13),
            ),
          ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final ResultsSummary data;
  const _SummaryCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final border = isDark ? AppColors.darkDivider : AppColors.lightDivider;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('CGPA',
                        style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant)),
                    Text(data.cgpa.toStringAsFixed(2),
                        style: theme.textTheme.displaySmall
                            ?.copyWith(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(AppLocalizations.of(context).translate('Credits earned'),
                      style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant)),
                  Text(fmtMark(data.creditsEarned),
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
          if (data.belowGoodStanding)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _WarningBox(
                  text:
                      AppLocalizations.of(context).translate('Your CGPA is below 2.20, the minimum for good standing. Please talk to your adviser.')),
            ),
        ],
      ),
    );
  }
}

class _SemesterHeader extends StatelessWidget {
  final SemesterResult semester;
  const _SemesterHeader({required this.semester});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('${semester.label}  •  Semester ${semester.semesterNo}',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ),
            Text('GPA ${semester.gpa.toStringAsFixed(2)}',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 2),
        Text(
            'Credits earned ${fmtMark(semester.creditsEarned)}  •  CGPA to date ${semester.cgpaToDate.toStringAsFixed(2)}',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        if (!semester.complete)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: _WarningBox(
                text:
                    'Some courses of this semester are not published yet. This GPA covers the published courses only.'),
          ),
        if (semester.complete && semester.belowGoodStanding)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: _WarningBox(text: 'GPA or CGPA is below 2.20 for this semester.'),
          ),
      ],
    );
  }
}

class _WarningBox extends StatelessWidget {
  final String text;
  const _WarningBox({required this.text});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: color, fontSize: 13))),
        ],
      ),
    );
  }
}
