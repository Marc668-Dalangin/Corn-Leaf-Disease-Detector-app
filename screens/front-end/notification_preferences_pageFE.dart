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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF2F7F39),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        centerTitle: true,
        title: const Text(
          'Notifications',
          style: TextStyle(
            color: Colors.white,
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
                          color: Colors.grey[700], fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
