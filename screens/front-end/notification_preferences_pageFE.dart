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
    final size = MediaQuery.of(context).size;
    final isTablet = size.shortestSide >= 600;
    final isLandscape = size.width > size.height;
    final uiScale = isTablet ? (isLandscape ? 0.88 : 0.92) : 1.0;
    final contentMaxWidth = isTablet ? (isLandscape ? 760.0 : 660.0) : 620.0;
    final horizontalPadding = isTablet ? (isLandscape ? 20.0 : 24.0) : 20.0;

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
                            value: _remindWeekly,
                            onChanged: _setRemindWeekly,
                            title: Text(
                              'Remind me weekly to check plants',
                              style: TextStyle(fontSize: 14 * uiScale),
                            ),
                          ),
                        ),
                        SizedBox(height: 12 * uiScale),
                        Text(
                          'This is a local preference UI (no push notifications implemented in this prototype).',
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
