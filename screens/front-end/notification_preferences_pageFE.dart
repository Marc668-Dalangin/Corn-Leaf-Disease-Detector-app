import 'package:flutter/material.dart';

import '../../storage/app_settings_storage.dart';

class NotificationPreferencesPageFE extends StatefulWidget {
  const NotificationPreferencesPageFE({super.key});

  @override
  State<NotificationPreferencesPageFE> createState() =>
      _NotificationPreferencesPageFEState();
}

class _NotificationPreferencesPageFEState
    extends State<NotificationPreferencesPageFE> {
  bool _remindWeekly = true;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final value = await AppSettingsStorage.instance.getRemindWeekly();
    if (!mounted) return;
    setState(() {
      _remindWeekly = value;
      _isLoading = false;
    });
  }

  Future<void> _setRemindWeekly(bool value) async {
    setState(() => _remindWeekly = value);
    await AppSettingsStorage.instance.setRemindWeekly(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final secondaryTextColor =
        theme.textTheme.bodyMedium?.color?.withOpacity(0.75) ?? Colors.grey;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor:
            theme.appBarTheme.backgroundColor ?? colorScheme.primary,
        elevation: 0,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios,
            color: theme.appBarTheme.foregroundColor ?? colorScheme.onPrimary,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        centerTitle: true,
        title: Text(
          'Notifications',
          style: TextStyle(
            color: theme.appBarTheme.foregroundColor ?? colorScheme.onPrimary,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Reminders',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      elevation: 0.5,
                      child: SwitchListTile(
                        value: _remindWeekly,
                        onChanged: _setRemindWeekly,
                        title: const Text('Remind me weekly to check plants'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'This is a local preference UI (no push notifications implemented in this prototype).',
                      style: TextStyle(
                          color: secondaryTextColor,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
