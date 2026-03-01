import 'package:flutter/material.dart';

class GuardianMonitoringTab extends StatelessWidget {
  const GuardianMonitoringTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Placeholder for map view
        Container(
          height: 200, // Placeholder for map height
          color: Colors.grey[300], // Just a placeholder color
          child: Center(
            child: const Text(
              'Map Placeholder (Google Maps Disabled)',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(height: 20),
        // Victim details
        ListTile(
          title: const Text("Victim Name: John Doe"),
          subtitle: const Text(
            "Status: Online\nLocation: 37.7749° N, 122.4194° W",
          ),
        ),
        ElevatedButton(onPressed: () {}, child: const Text("Send SOS Alert")),
      ],
    );
  }
}
