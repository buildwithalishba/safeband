import 'package:firebase_database/firebase_database.dart';

class GuardianHistoryItem {
  final String id;
  final String guardianId;
  final String victimId;
  final String rawLink;
  final String smsText;
  final double lat;
  final double lng;
  final int openedAt;

  const GuardianHistoryItem({
    required this.id,
    required this.guardianId,
    required this.victimId,
    required this.rawLink,
    required this.smsText,
    required this.lat,
    required this.lng,
    required this.openedAt,
  });

  factory GuardianHistoryItem.fromMap(String id, Map<dynamic, dynamic> map) {
    return GuardianHistoryItem(
      id: id,
      guardianId: (map['guardianId'] ?? '').toString(),
      victimId: (map['victimId'] ?? '').toString(),
      rawLink: (map['rawLink'] ?? '').toString(),
      smsText: (map['smsText'] ?? '').toString(),
      lat: _toDouble(map['lat']),
      lng: _toDouble(map['lng']),
      openedAt: _toInt(map['openedAt']),
    );
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class GuardianHistoryService {
  GuardianHistoryService({FirebaseDatabase? database})
    : _database = database ?? FirebaseDatabase.instance;

  final FirebaseDatabase _database;

  DatabaseReference _historyRef(String guardianId) {
    return _database.ref().child('guardian_history').child(guardianId);
  }

  Future<void> saveOpenedSmsLink({
    required String guardianId,
    required String victimId,
    required String rawLink,
    required String smsText,
    required double lat,
    required double lng,
  }) async {
    final ref = _historyRef(guardianId).push();

    await ref.set({
      'guardianId': guardianId,
      'victimId': victimId,
      'rawLink': rawLink,
      'smsText': smsText,
      'lat': lat,
      'lng': lng,
      'openedAt': ServerValue.timestamp,
    });
  }

  Stream<List<GuardianHistoryItem>> watchHistory(String guardianId) {
    return _historyRef(guardianId).onValue.map((event) {
      final value = event.snapshot.value;

      if (value == null || value is! Map) {
        return <GuardianHistoryItem>[];
      }

      final items = value.entries.map((entry) {
        final key = entry.key.toString();
        final raw = Map<dynamic, dynamic>.from(entry.value as Map);
        return GuardianHistoryItem.fromMap(key, raw);
      }).toList();

      items.sort((a, b) => b.openedAt.compareTo(a.openedAt));
      return items;
    });
  }

  Future<void> clearHistory(String guardianId) async {
    if (guardianId.trim().isEmpty) return;
    await _historyRef(guardianId).remove();
  }

  Future<void> deleteHistoryItem({
    required String guardianId,
    required String historyId,
  }) async {
    if (guardianId.trim().isEmpty || historyId.trim().isEmpty) return;
    await _historyRef(guardianId).child(historyId).remove();
  }

  Future<void> deleteSelectedHistory({
    required String guardianId,
    required List<String> historyIds,
  }) async {
    if (guardianId.trim().isEmpty || historyIds.isEmpty) return;

    final updates = <String, dynamic>{};

    for (final id in historyIds) {
      final trimmed = id.trim();
      if (trimmed.isNotEmpty) {
        updates[trimmed] = null;
      }
    }

    if (updates.isEmpty) return;

    await _historyRef(guardianId).update(updates);
  }
}
