import 'package:flutter/material.dart';

import 'victim_models.dart';
import 'victim_widgets.dart';

class VictimActivityTab extends StatelessWidget {
  final List<ActivityModel> activities;

  const VictimActivityTab({super.key, required this.activities});

  String _timeAgo(DateTime time) {
    final Duration diff = DateTime.now().difference(time);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hr ago';
    return '${diff.inDays} day ago';
  }

  @override
  Widget build(BuildContext context) {
    if (activities.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: EmptyStateCard(),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: activities.length,
      itemBuilder: (context, index) {
        final ActivityModel activity = activities[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ActivityPreviewCard(
            activity: activity,
            trailingText: _timeAgo(activity.time),
          ),
        );
      },
    );
  }
}
