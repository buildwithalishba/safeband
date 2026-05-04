import 'package:flutter/material.dart';

class DashboardActionModel {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  DashboardActionModel({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class GuardianModel {
  final String id;
  final String name;
  final String relation;
  final String phone;

  GuardianModel({
    required this.id,
    required this.name,
    required this.relation,
    required this.phone,
  });

  factory GuardianModel.fromMap(String id, Map<dynamic, dynamic> map) {
    return GuardianModel(
      id: id,
      name: map['name']?.toString() ?? '',
      relation: map['relation']?.toString() ?? '',
      phone: map['phone']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {'name': name, 'relation': relation, 'phone': phone};
  }
}

class ActivityModel {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final DateTime time;

  ActivityModel({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.time,
  });
}

class RecordedClipModel {
  final String title;
  final Duration duration;
  final DateTime createdAt;

  RecordedClipModel({
    required this.title,
    required this.duration,
    required this.createdAt,
  });
}

class TrackingScreenResult {
  final String location;
  final bool sharingLocation;
  final DateTime lastUpdated;
  final bool isInsideSafeZone;

  TrackingScreenResult({
    required this.location,
    required this.sharingLocation,
    required this.lastUpdated,
    required this.isInsideSafeZone,
  });
}
