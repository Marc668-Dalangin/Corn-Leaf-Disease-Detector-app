import 'package:flutter/material.dart';

import '../../storage/app_settings_storage.dart';

class ThemeToggleWidget extends StatefulWidget {
  const ThemeToggleWidget({super.key});

  @override
  State<ThemeToggleWidget> createState() => _ThemeToggleWidgetState();
}

class _ThemeToggleWidgetState extends State<ThemeToggleWidget> {
  bool _loading = true;
  bool _dark = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final mode = await AppSettingsStorage.instance.getThemeMode();
    // stored values: 'light' | 'dark'
    final dark = mode == 'dark';
    if (!mounted) return;
    setState(() {
      _dark = dark;
      _loading = false;
    });
  }

  Future<void> _setDark(bool value) async {
    setState(() => _dark = value);
    await AppSettingsStorage.instance.setThemeMode(value ? 'dark' : 'light');

    // Apply without waiting by rebuilding theme from ThemeMode through MaterialApp.
    // Since MaterialApp isn't rebuilt from here, we rely on the app reading
    // themeMode at startup. To keep this prototype consistent (no provider),
    // show a hint.
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Theme updated. Restart the app to apply.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0.5,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
        child: _loading
            ? const Padding(
                padding: EdgeInsets.all(16.0),
                child: LinearProgressIndicator(),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  SwitchListTile(
                    value: _dark,
                    onChanged: _setDark,
                    title: const Text('Dark theme'),
                    subtitle: const Text('Switch between light/dark'),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
      ),
    );
  }
}
