import 'package:flutter/material.dart';

import '../../services/daily_reminder_notification_service.dart';
import '../../storage/app_settings_storage.dart';

class NotificationPreferencesPageFE extends StatefulWidget {
  const NotificationPreferencesPageFE({super.key});

  @override
  State<NotificationPreferencesPageFE> createState() =>
      _NotificationPreferencesPageFEState();
}

class _NotificationPreferencesPageFEState
    extends State<NotificationPreferencesPageFE> {
  bool _remindDaily = true;
  bool _isLoading = true;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final value = await AppSettingsStorage.instance.getDailyReminder();
    if (!mounted) return;
    setState(() {
      _remindDaily = value;
      _isLoading = false;
    });
  }

  Future<void> _setRemindDaily(bool value) async {
    setState(() => _isUpdating = true);
    try {
      final enabled = await DailyReminderNotificationService.instance
          .setDailyReminderEnabled(value);
      if (!mounted) return;
      if (!enabled) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Notifications are unavailable or not permitted. Check your device notification settings.',
            ),
          ),
        );
        return;
      }
      await AppSettingsStorage.instance.setDailyReminder(value);
      if (!mounted) return;
      setState(() => _remindDaily = value);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update the reminder: $error')),
      );
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;
    final uiScale = isTablet ? (isLandscape ? 0.88 : 0.92) : 1.0;
    final contentMaxWidth = isTablet ? (isLandscape ? 760.0 : 660.0) : 620.0;
    final horizontalPadding = isTablet ? (isLandscape ? 20.0 : 24.0) : 20.0;

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final secondaryTextColor =
        theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.75) ??
            Colors.grey;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor:
            theme.appBarTheme.backgroundColor ?? colorScheme.primary,
        elevation: 0,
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
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: 20 * uiScale,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: contentMaxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reminders',
                          style: TextStyle(
                            fontSize: 16 * uiScale,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        SizedBox(height: 12 * uiScale),
                        Card(
                          elevation: 0.5,
                          child: SwitchListTile(
                            value: _remindDaily,
                            onChanged: _isUpdating ? null : _setRemindDaily,
                            title: Text(
                              'Remind me daily to check plants',
                              style: TextStyle(fontSize: 14 * uiScale),
                            ),
                          ),
                        ),
                        SizedBox(height: 12 * uiScale),
                        Text(
                          'Daily reminder to check your corn plants for possible leaf diseases.',
                          style: TextStyle(
                            color: secondaryTextColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 14 * uiScale,
                          ),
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
