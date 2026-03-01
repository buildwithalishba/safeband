import 'package:flutter/material.dart';

class GuardianAlertsTab extends StatelessWidget {
  const GuardianAlertsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SOS Alerts')),
      body: ListView.builder(
        itemCount: 5, // Example alert count
        itemBuilder: (context, index) {
          return Card(
            margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 4,
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              title: const Text('SOS Alert from John Doe'),
              subtitle: const Text(
                'Location: 37.7749° N, 122.4194° W\nTime: 2 minutes ago',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.check_circle, color: Colors.green),
                onPressed: () {},
              ),
            ),
          );
        },
      ),
    );
  }
}
