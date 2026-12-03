import 'package:flutter/material.dart';
import '../services/app_localizations.dart';
import '../services/language_controller.dart';
import '../theme/theme_controller.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final isBangla = strings.isBangla;
    final isDark = themeController.mode == ThemeMode.dark;
    return Scaffold(
      appBar: AppBar(title: Text(strings.settings)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(isBangla ? 'পছন্দসমূহ' : 'Preferences',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.language),
              title: Text(isBangla ? 'ভাষা' : 'Language'),
              subtitle: Text(isBangla ? 'বাংলা / English' : 'English / Bangla'),
              trailing: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'en', label: Text('EN')),
                  ButtonSegment(value: 'bn', label: Text('BN')),
                ],
                selected: {isBangla ? 'bn' : 'en'},
                onSelectionChanged: (value) =>
                    languageController.setLanguage(value.first),
              ),
            ),
          ),
          Card(
            child: SwitchListTile(
              secondary: Icon(isDark ? Icons.dark_mode : Icons.light_mode),
              title: Text(isBangla ? 'ডার্ক থিম' : 'Dark theme'),
              subtitle: Text(isBangla
                  ? 'লাইট ও ডার্ক থিম পরিবর্তন করুন'
                  : 'Switch between light and dark appearance'),
              value: isDark,
              onChanged: (value) => themeController.setMode(
                value ? ThemeMode.dark : ThemeMode.light,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
