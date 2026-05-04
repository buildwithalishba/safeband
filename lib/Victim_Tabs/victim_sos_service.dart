import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:geolocator/geolocator.dart';

import 'victim_models.dart';

class SosActivationResult {
  final String alertId;
  final double latitude;
  final double longitude;
  final String osmUrl;
  final DateTime createdAt;
  final List<String> recipients;

  const SosActivationResult({
    required this.alertId,
    required this.latitude,
    required this.longitude,
    required this.osmUrl,
    required this.createdAt,
    required this.recipients,
  });
}

class VictimSosService {
  final FirebaseAuth _auth;
  final FirebaseDatabase _database;

  VictimSosService({FirebaseAuth? auth, FirebaseDatabase? database})
    : _auth = auth ?? FirebaseAuth.instance,
      _database = database ?? FirebaseDatabase.instance;

  Future<SosActivationResult> activateSos({
    required List<GuardianModel> guardians,
    required String locationLabel,
  }) async {
    final User? user = _auth.currentUser;
    if (user == null) {
      throw Exception('User login required before SOS.');
    }

    if (guardians.isEmpty) {
      throw Exception('At least one guardian is required.');
    }

    await _ensureLocationPermission();

    final Position position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );

    final DateTime now = DateTime.now();
    final int nowMs = now.millisecondsSinceEpoch;
    final double lat = position.latitude;
    final double lng = position.longitude;
    final String osmUrl = _buildOsmUrl(lat, lng);

    final DatabaseReference activeRef = _database.ref('active_sos/${user.uid}');
    final DatabaseReference historyRef = _database
        .ref('sos_history/${user.uid}')
        .push();

    final String alertId = historyRef.key!;

    final List<String> recipients = guardians
        .map((guardian) => _guardianKey(guardian))
        .where((key) => key.isNotEmpty)
        .toList();

    final Map<String, dynamic> payload = <String, dynamic>{
      'alertId': alertId,
      'victimId': user.uid,
      'victimEmail': user.email ?? '',
      'status': 'active',
      'type': 'sos',
      'locationLabel': locationLabel,
      'lat': lat,
      'lng': lng,
      'osmUrl': osmUrl,
      'createdAt': nowMs,
      'updatedAt': nowMs,
      'safeMarkedAt': null,
      'recipients': recipients,
    };

    await Future.wait([
      activeRef.set(payload),
      historyRef.set(payload),
      _pushAlertToGuardians(
        guardians: guardians,
        alertId: alertId,
        victimId: user.uid,
        victimEmail: user.email ?? '',
        locationLabel: locationLabel,
        lat: lat,
        lng: lng,
        osmUrl: osmUrl,
        createdAt: nowMs,
      ),
    ]);

    return SosActivationResult(
      alertId: alertId,
      latitude: lat,
      longitude: lng,
      osmUrl: osmUrl,
      createdAt: now,
      recipients: recipients,
    );
  }

  Future<void> markSafe({required String alertId}) async {
    final User? user = _auth.currentUser;
    if (user == null) {
      throw Exception('User login required.');
    }

    final int safeAt = DateTime.now().millisecondsSinceEpoch;

    await Future.wait([
      _database.ref('active_sos/${user.uid}').update({
        'status': 'safe',
        'updatedAt': safeAt,
        'safeMarkedAt': safeAt,
      }),
      if (alertId.trim().isNotEmpty)
        _database.ref('sos_history/${user.uid}/$alertId').update({
          'status': 'safe',
          'updatedAt': safeAt,
          'safeMarkedAt': safeAt,
        }),
      _markGuardianAlertsSafe(user.uid, alertId, safeAt),
    ]);
  }

  Future<void> _pushAlertToGuardians({
    required List<GuardianModel> guardians,
    required String alertId,
    required String victimId,
    required String victimEmail,
    required String locationLabel,
    required double lat,
    required double lng,
    required String osmUrl,
    required int createdAt,
  }) async {
    final List<Future<void>> writes = <Future<void>>[];

    for (final guardian in guardians) {
      final String guardianKey = _guardianKey(guardian);
      if (guardianKey.isEmpty) continue;

      final Map<String, dynamic> guardianPayload = <String, dynamic>{
        'alertId': alertId,
        'victimId': victimId,
        'victimEmail': victimEmail,
        'guardianKey': guardianKey,
        'status': 'active',
        'type': 'sos',
        'locationLabel': locationLabel,
        'lat': lat,
        'lng': lng,
        'osmUrl': osmUrl,
        'createdAt': createdAt,
        'updatedAt': createdAt,
      };

      writes.add(
        _database
            .ref('guardian_alerts/$guardianKey/$alertId')
            .set(guardianPayload),
      );
    }

    await Future.wait(writes);
  }

  Future<void> _markGuardianAlertsSafe(
    String victimId,
    String alertId,
    int safeAt,
  ) async {
    final DatabaseReference ref = _database.ref('guardian_alerts');
    final DataSnapshot snapshot = await ref.get();

    if (!snapshot.exists) return;

    final Object? raw = snapshot.value;
    if (raw is! Map) return;

    final List<Future<void>> updates = <Future<void>>[];

    raw.forEach((guardianKey, guardianAlerts) {
      if (guardianAlerts is Map && guardianAlerts[alertId] != null) {
        updates.add(
          _database.ref('guardian_alerts/$guardianKey/$alertId').update({
            'status': 'safe',
            'updatedAt': safeAt,
            'safeMarkedAt': safeAt,
          }),
        );
      }
    });

    await Future.wait(updates);
  }

  String _guardianKey(GuardianModel guardian) {
    final String phone = guardian.phone.trim();
    return phone.replaceAll(RegExp(r'[^0-9]'), '');
  }

  Future<void> _ensureLocationPermission() async {
    final bool enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw Exception('Please enable location services first.');
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception('Location permission denied.');
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission permanently denied. Enable it from app settings.',
      );
    }
  }

  String _buildOsmUrl(double lat, double lng) {
    return 'https://www.openstreetmap.org/?mlat=$lat&mlon=$lng#map=18/$lat/$lng';
  }
}
