import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../features/legal/privacy_notice_page.dart';
import '../../features/legal/terms_conditions_page.dart';
import '../../features/legal/user_consent_view_page.dart';
import '../../main.dart';
import '../login_page.dart';

class ProfilePageFE extends StatelessWidget {
  const ProfilePageFE({super.key});

  Future<String?> _resolveUsername() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final username = snap.data()?['username'] as String?;
      if (username == null || username.trim().isEmpty) return null;
      return username;
    } catch (_) {
      return null;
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

    final user = FirebaseAuth.instance.currentUser;
    final isGuest = user == null || user.isAnonymous;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final selectedThemeMode =
        theme.brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light;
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
          'Profile',
          style: TextStyle(
            color: theme.appBarTheme.foregroundColor ?? colorScheme.onPrimary,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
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
                    Center(
                      child: Container(
                        width: 120 * uiScale,
                        height: 120 * uiScale,
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Icon(
                          Icons.person,
                          size: 60 * uiScale,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                    SizedBox(height: 18 * uiScale),
                    Center(
                      child: isGuest
                          ? Text(
                              'Guest User',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 22 * uiScale,
                                fontWeight: FontWeight.w900,
                              ),
                            )
                          : FutureBuilder<String?>(
                              future: _resolveUsername(),
                              builder: (context, snapshot) {
                                final fallback =
                                    (user.email?.isNotEmpty == true)
                                        ? user.email!
                                        : user.uid;
                                final name = snapshot.data;
                                if (snapshot.connectionState ==
                                    ConnectionState.waiting) {
                                  return Text(
                                    'Loading...',
                                    style: TextStyle(
                                      fontFamily: 'Arial',
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14 * uiScale,
                                    ),
                                  );
                                }
                                return Text(
                                  name ?? fallback,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 22 * uiScale,
                                    fontWeight: FontWeight.w900,
                                  ),
                                );
                              },
                            ),
                    ),
                    SizedBox(height: 10 * uiScale),
                    Center(
                      child: Text(
                        isGuest
                            ? 'No email available'
                            : (user.email ?? 'No email'),
                        style: TextStyle(
                          color: secondaryTextColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 14 * uiScale,
                        ),
                      ),
                    ),
                    if (isGuest) ...[
                      SizedBox(height: 18 * uiScale),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const LoginPage()),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: colorScheme.primary,
                            padding:
                                EdgeInsets.symmetric(vertical: 14 * uiScale),
                          ),
                          icon: Icon(Icons.login, color: colorScheme.onPrimary),
                          label: Text(
                            'Login to your account',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14 * uiScale,
                            ),
                          ),
                        ),
                      ),
                    ],
                    SizedBox(height: 22 * uiScale),
                    Text(
                      'Privacy & Legal',
                      style: TextStyle(
                          fontSize: 16 * uiScale, fontWeight: FontWeight.w900),
                    ),
                    SizedBox(height: 8 * uiScale),
                    Card(
                      elevation: 0.5,
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.shield_outlined),
                            title: Text(
                              'Privacy Notice',
                              style: TextStyle(fontSize: 14 * uiScale),
                            ),
                            subtitle: Text(
                              'View how your information is handled.',
                              style: TextStyle(fontSize: 12 * uiScale),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const PrivacyNoticePage(),
                                ),
                              );
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.description_outlined),
                            title: Text(
                              'Terms and Conditions',
                              style: TextStyle(fontSize: 14 * uiScale),
                            ),
                            subtitle: Text(
                              'Read the application\'s usage terms.',
                              style: TextStyle(fontSize: 12 * uiScale),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const TermsConditionsPage(),
                                ),
                              );
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.verified_user_outlined),
                            title: Text(
                              'User Consent',
                              style: TextStyle(fontSize: 14 * uiScale),
                            ),
                            subtitle: Text(
                              'Review the consent statement again.',
                              style: TextStyle(fontSize: 12 * uiScale),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const UserConsentViewPage(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 16 * uiScale),
                    Text(
                      'Preferences',
                      style: TextStyle(
                          fontSize: 16 * uiScale, fontWeight: FontWeight.w900),
                    ),
                    SizedBox(height: 8 * uiScale),
                    Card(
                      elevation: 0.5,
                      child: ListTile(
                        leading: const Icon(Icons.notifications),
                        title: Text(
                          'Notification preferences',
                          style: TextStyle(fontSize: 14 * uiScale),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.of(context)
                              .pushNamed('/notification_preferences');
                        },
                      ),
                    ),
                    SizedBox(height: 16 * uiScale),
                    Text(
                      'Appearance',
                      style: TextStyle(
                          fontSize: 16 * uiScale, fontWeight: FontWeight.w900),
                    ),
                    SizedBox(height: 8 * uiScale),
                    Card(
                      elevation: 0.5,
                      child: Column(
                        children: [
                          RadioListTile<ThemeMode>(
                            value: ThemeMode.light,
                            groupValue: selectedThemeMode,
                            title: Text('Light Theme',
                                style: TextStyle(fontSize: 14 * uiScale)),
                            secondary: const Icon(Icons.light_mode),
                            onChanged: (mode) async {
                              if (mode == null) return;
                              await App.of(context)?.setThemeMode(mode);
                            },
                          ),
                          RadioListTile<ThemeMode>(
                            value: ThemeMode.dark,
                            groupValue: selectedThemeMode,
                            title: Text('Dark Theme',
                                style: TextStyle(fontSize: 14 * uiScale)),
                            secondary: const Icon(Icons.dark_mode),
                            onChanged: (mode) async {
                              if (mode == null) return;
                              await App.of(context)?.setThemeMode(mode);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
