import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'auth_screen.dart';
import 'tabs/guardian_monitoring_tab.dart'; // Import your tab files
import 'tabs/guardian_alerts_tab.dart';
import 'tabs/guardian_history_tab.dart';
import 'tabs/guardian_settings_tab.dart';

class GuardianDashboard extends StatelessWidget {
  const GuardianDashboard({super.key});

  // Logout function to sign out the user
  Future<void> _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4, // Number of tabs
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Guardian Dashboard'),
          actions: [
            IconButton(
              onPressed: () => _logout(context), // Logout button
              icon: const Icon(Icons.logout),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: "Monitoring"), // Victim's location and path
              Tab(text: "Alerts"), // SOS alerts and notifications
              Tab(text: "History"), // Victim's movement history
              Tab(text: "Settings"), // Safe zone and app settings
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            GuardianMonitoringTab(), // Tab for monitoring victim's location
            GuardianAlertsTab(), // Tab for viewing and managing alerts
            GuardianHistoryTab(), // Tab for showing movement history
            GuardianSettingsTab(), // Tab for settings and safe zones
          ],
        ),
      ),
    );
  }
}
