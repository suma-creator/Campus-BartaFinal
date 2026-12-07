import 'package:flutter/material.dart';
import '../services/language_controller.dart';
import '../services/app_localizations.dart';
import '../theme/app_colors.dart';

class LanguageSelectionScreen extends StatefulWidget {
  final bool isFirstLaunch;
  final VoidCallback? onComplete;

  const LanguageSelectionScreen({
    super.key,
    this.isFirstLaunch = false,
    this.onComplete,
  });

  @override
  State<LanguageSelectionScreen> createState() => _LanguageSelectionScreenState();
}

class _LanguageSelectionScreenState extends State<LanguageSelectionScreen> {
  late String _selected;

  @override
  void initState() {
    super.initState();
    _selected = languageController.locale?.languageCode ?? 'en';
  }

  Future<void> _continue() async {
    await languageController.setLanguage(_selected);
    if (!mounted) return;
    if (widget.onComplete != null) {
      widget.onComplete!.call();
    } else if (!widget.isFirstLaunch) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = _selected == 'bn';
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 18),
              child: Column(
                children: [
                  const Spacer(),
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.language, size: 38, color: AppColors.charcoal),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Choose your language',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text('ভাষা নির্বাচন করুন',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(color: AppColors.gray)),
                  const SizedBox(height: 28),
                  _languageOption(
                    code: 'en',
                    title: 'English',
                    subtitle: 'Use the app in English',
                    selected: _selected == 'en',
                  ),
                  const SizedBox(height: 14),
                  _languageOption(
                    code: 'bn',
                    title: 'বাংলা',
                    subtitle: 'বাংলায় অ্যাপ ব্যবহার করুন',
                    selected: _selected == 'bn',
                  ),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: _continue,
                      child: Text(isBangla ? 'চালিয়ে যান' : 'Continue'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isBangla
                        ? 'এই সেটিং পরে পরিবর্তন করতে পারবেন'
                        : 'You can change this later in Settings',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(color: AppColors.gray),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _languageOption({
    required String code,
    required String title,
    required String subtitle,
    required bool selected,
  }) {
    return InkWell(
      onTap: () => setState(() => _selected = code),
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withOpacity(.12) : Theme.of(context).cardColor,
          border: Border.all(
            color: selected ? AppColors.primary : Theme.of(context).dividerColor,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(subtitle, style: TextStyle(color: AppColors.gray)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.circle_outlined,
              color: selected ? AppColors.primary : AppColors.gray,
            ),
          ],
        ),
      ),
    );
  }
}
