import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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
    final user = FirebaseAuth.instance.currentUser;
    final isGuest = user == null;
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child:
                      Icon(Icons.person, size: 60, color: colorScheme.primary),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: isGuest
                    ? const Text(
                        'Guest User',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      )
                    : FutureBuilder<String?>(
                        future: _resolveUsername(),
                        builder: (context, snapshot) {
                          final fallback = user?.email ?? user?.uid ?? 'User';
                          final name = snapshot.data;
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Text('Loading...',
                                style: TextStyle(fontWeight: FontWeight.w800));
                          }
                          return Text(
                            name ?? fallback,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  isGuest ? 'No email available' : (user.email ?? 'No email'),
                  style: TextStyle(
                      color: secondaryTextColor, fontWeight: FontWeight.w600),
                ),
              ),
              if (isGuest) ...[
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const LoginPage()),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorScheme.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: Icon(Icons.login, color: colorScheme.onPrimary),
                    label: const Text(
                      'Login to your account',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              const Text(
                'Preferences',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 0.5,
                child: ListTile(
                  leading: const Icon(Icons.notifications),
                  title: const Text('Notification preferences'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context)
                        .pushNamed('/notification_preferences');
                  },
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Appearance',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 0.5,
                child: Column(
                  children: [
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.light,
                      groupValue: selectedThemeMode,
                      title: const Text('Light Theme'),
                      secondary: const Icon(Icons.light_mode),
                      onChanged: (mode) async {
                        if (mode == null) return;
                        await App.of(context)?.setThemeMode(mode);
                      },
                    ),
                    RadioListTile<ThemeMode>(
                      value: ThemeMode.dark,
                      groupValue: selectedThemeMode,
                      title: const Text('Dark Theme'),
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
    );
  }
}
