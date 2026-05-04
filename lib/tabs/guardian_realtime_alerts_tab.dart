import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

class GuardianRealtimeAlertsTab extends StatelessWidget {
  final String guardianPhone;
  final void Function(double lat, double lng, String label) onOpenLocationInApp;

  const GuardianRealtimeAlertsTab({
    super.key,
    required this.guardianPhone,
    required this.onOpenLocationInApp,
  });
  String _guardianKey(String phone) {
    return phone.trim().replaceAll(RegExp(r'[^0-9]'), '');
  }

  String _formatDateTime(int millis) {
    if (millis <= 0) return 'Unknown time';

    final DateTime dt = DateTime.fromMillisecondsSinceEpoch(millis).toLocal();
    final int hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final String minute = dt.minute.toString().padLeft(2, '0');
    final String suffix = dt.hour >= 12 ? 'PM' : 'AM';

    return '${dt.day}/${dt.month}/${dt.year}  $hour:$minute $suffix';
  }

  Future<void> _deleteAlert({
    required BuildContext context,
    required String guardianKey,
    required _GuardianAlertItem alert,
  }) async {
    final bool shouldDelete =
        await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              title: const Text(
                'Delete Alert?',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              content: const Text(
                'Do you want to delete this alert? It will only be removed from the guardian alerts list.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(context, true),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Delete'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Color(0xFFD32F2F),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            );
          },
        ) ??
        false;

    if (!shouldDelete) return;

    try {
      await FirebaseDatabase.instance
          .ref('guardian_alerts/$guardianKey/${alert.alertId}')
          .remove();

      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Alert deleted successfully'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFF2E7D32),
          ),
        );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Could not delete alert: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFFD32F2F),
          ),
        );
    }
  }

  Future<void> _deleteAllAlerts({
    required BuildContext context,
    required String guardianKey,
  }) async {
    final bool shouldDelete =
        await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              title: const Text(
                'Delete All Alerts?',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              content: const Text(
                'Do you want to delete all alerts? This action cannot be undone.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(context, true),
                  icon: const Icon(Icons.delete_forever_rounded),
                  label: const Text('Delete All'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Color(0xFFD32F2F),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            );
          },
        ) ??
        false;

    if (!shouldDelete) return;

    try {
      await FirebaseDatabase.instance
          .ref('guardian_alerts/$guardianKey')
          .remove();

      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('All alerts deleted successfully'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color(0xFF2E7D32),
          ),
        );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Could not delete alerts: $e'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFFD32F2F),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final String guardianKey = _guardianKey(guardianPhone);

    if (guardianKey.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE0E6F5)),
            ),
            child: const Text(
              'Guardian phone number available nahi hai.\n\nRealtime alerts dikhane ke liye guardian account ke sath same phone number linked hona chahiye.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      );
    }

    final DatabaseReference ref = FirebaseDatabase.instance.ref(
      'guardian_alerts/$guardianKey',
    );

    return StreamBuilder<DatabaseEvent>(
      stream: ref.onValue,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Alerts load nahi ho rahay'));
        }

        if (!snapshot.hasData || snapshot.data!.snapshot.value == null) {
          return const Center(child: Text('Abhi koi alert receive nahi hua'));
        }

        final Object? raw = snapshot.data!.snapshot.value;
        if (raw is! Map) {
          return const Center(child: Text('Invalid alerts data'));
        }

        final List<_GuardianAlertItem> alerts = raw.entries.map((entry) {
          final String alertId = entry.key.toString();
          final Map<dynamic, dynamic> map = Map<dynamic, dynamic>.from(
            entry.value as Map,
          );

          return _GuardianAlertItem.fromMap(alertId, map);
        }).toList();

        alerts.sort((a, b) => b.createdAt.compareTo(a.createdAt));

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: alerts.length + 1,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            if (index == 0) {
              return Row(
                children: [
                  Expanded(
                    child: Text(
                      '${alerts.length} Alerts',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _deleteAllAlerts(
                      context: context,
                      guardianKey: guardianKey,
                    ),
                    icon: const Icon(Icons.delete_forever_rounded),
                    label: const Text('Delete All'),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFD32F2F),
                    ),
                  ),
                ],
              );
            }

            final _GuardianAlertItem alert = alerts[index - 1];
            final bool isActive = alert.status == 'active';

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isActive
                      ? const Color(0xFFFFCDD2)
                      : const Color(0xFFC8E6C9),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: isActive
                            ? const Color(0xFFFFEBEE)
                            : const Color(0xFFE8F5E9),
                        child: Icon(
                          isActive
                              ? Icons.warning_amber_rounded
                              : Icons.check_circle_rounded,
                          color: isActive
                              ? const Color(0xFFD32F2F)
                              : const Color(0xFF2E7D32),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          isActive ? 'Active SOS Alert' : 'Victim Marked Safe',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete alert',
                        onPressed: () => _deleteAlert(
                          context: context,
                          guardianKey: guardianKey,
                          alert: alert,
                        ),
                        icon: const Icon(Icons.delete_outline_rounded),
                        color: const Color(0xFFD32F2F),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Victim: ${alert.victimEmail}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Location: ${alert.locationLabel}',
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Lat: ${alert.lat}, Lng: ${alert.lng}',
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Time: ${_formatDateTime(alert.createdAt)}',
                    style: const TextStyle(fontSize: 14),
                  ),
                  if (alert.safeMarkedAt != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Safe at: ${_formatDateTime(alert.safeMarkedAt!)}',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        onOpenLocationInApp(
                          alert.lat,
                          alert.lng,
                          alert.locationLabel,
                        );
                      },
                      icon: const Icon(Icons.map_rounded),
                      label: const Text('Open in Monitor Map'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _GuardianAlertItem {
  final String alertId;
  final String victimId;
  final String victimEmail;
  final String locationLabel;
  final double lat;
  final double lng;
  final String osmUrl;
  final String status;
  final int createdAt;
  final int updatedAt;
  final int? safeMarkedAt;

  const _GuardianAlertItem({
    required this.alertId,
    required this.victimId,
    required this.victimEmail,
    required this.locationLabel,
    required this.lat,
    required this.lng,
    required this.osmUrl,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.safeMarkedAt,
  });

  factory _GuardianAlertItem.fromMap(
    String alertId,
    Map<dynamic, dynamic> map,
  ) {
    return _GuardianAlertItem(
      alertId: alertId,
      victimId: (map['victimId'] ?? '').toString(),
      victimEmail: (map['victimEmail'] ?? '').toString(),
      locationLabel: (map['locationLabel'] ?? 'Unknown location').toString(),
      lat: _toDouble(map['lat']),
      lng: _toDouble(map['lng']),
      osmUrl: (map['osmUrl'] ?? '').toString(),
      status: (map['status'] ?? 'active').toString(),
      createdAt: _toInt(map['createdAt']),
      updatedAt: _toInt(map['updatedAt']),
      safeMarkedAt: map['safeMarkedAt'] == null
          ? null
          : _toInt(map['safeMarkedAt']),
    );
  }

  static double _toDouble(dynamic value) {
    if (value is double) return value;
    if (value is int) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0.0;
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value.toString()) ?? 0;
  }
}
