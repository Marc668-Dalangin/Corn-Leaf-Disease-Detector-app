import 'package:flutter/material.dart';

import 'notification_preferences_pageFE.dart';
import 'profile_pageFE.dart';
import 'trash_pageFE.dart';

class ProfileAndSettingsRoutes {
  const ProfileAndSettingsRoutes();

  static Map<String, WidgetBuilder> routes = {
    '/notification_preferences': (context) =>
        const NotificationPreferencesPageFE(),
    '/profile': (context) => const ProfilePageFE(),
    '/trash': (context) => const TrashPageFE(),
  };
}
