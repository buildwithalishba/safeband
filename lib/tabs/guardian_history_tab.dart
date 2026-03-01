import 'package:flutter/material.dart';

class GuardianHistoryTab extends StatelessWidget {
  const GuardianHistoryTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Victim History')),
      body: ListView.builder(
        itemCount: 5, // Example history logs
        itemBuilder: (context, index) {
          return Card(
            margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 4,
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              title: const Text('Victim John Doe - Movement Log'),
              subtitle: const Text(
                'Location: 37.7749° N, 122.4194° W\nTime: 2 hours ago',
              ),
            ),
          );
        },
      ),
    );
  }
}
