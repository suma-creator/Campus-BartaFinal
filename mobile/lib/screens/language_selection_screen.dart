import 'package:flutter/material.dart';
import '../services/language_controller.dart';
import '../services/app_localizations.dart';
import '../theme/app_colors.dart';

class LanguageSelectionScreen extends StatelessWidget {
  final bool isFirstLaunch;
  final VoidCallback? onComplete;

  const LanguageSelectionScreen({
    super.key,
    this.isFirstLaunch = false,
    this.onComplete,
  });

  Future<void> _select(BuildContext context, String code) async {
    await languageController.setLanguage(code);
    if (!context.mounted) return;
    if (onComplete != null) {
      onComplete!.call();
    } else if (!isFirstLaunch) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentLocale = languageController.locale;
    final bangla = currentLocale?.languageCode == 'bn';
    final strings = currentLocale == null ? null : AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.language, size: 54, color: AppColors.primary),
                  const SizedBox(height: 22),
                  Text(
                    isFirstLaunch
                        ? 'Choose your language'
                        : strings!.changeLanguage,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isFirstLaunch
                        ? 'Select the language you want to use in Campus Barta.'
                        : (bangla ? 'Campus Barta ব্যবহারের জন্য ভাষা নির্বাচন করুন।' : 'Select your preferred language for Campus Barta.'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 30),
                  OutlinedButton(
                    onPressed: () => _select(context, 'bn'),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18)),
                    child: const Text('বাংলা', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () => _select(context, 'en'),
                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18)),
                    child: const Text('English', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
