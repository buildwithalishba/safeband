import 'package:flutter/foundation.dart';

@immutable
class GuardianGeoPoint {
  final double lat;
  final double lng;
  final String? label;

  const GuardianGeoPoint({required this.lat, required this.lng, this.label});

  @override
  String toString() => 'GuardianGeoPoint(lat: $lat, lng: $lng, label: $label)';
}

GuardianGeoPoint? parseGuardianLocationUri(Uri uri) {
  double? lat;
  double? lng;
  String? label;

  final scheme = uri.scheme.toLowerCase();
  final host = uri.host.toLowerCase();
  final path = uri.path.toLowerCase();

  // Firebase Hosting App Link
  // https://safeband-e9c1b.web.app/alert?lat=24.8607&lng=67.0011&label=SafeBand
  if (scheme == 'https' &&
      host == 'safeband-e9c1b.web.app' &&
      path == '/alert') {
    lat = _toDouble(uri.queryParameters['lat']);
    lng = _toDouble(uri.queryParameters['lng']);
    label = uri.queryParameters['label'];
  }
  // Optional old custom scheme support
  // safeband://alert?lat=24.8607&lng=67.0011&label=SafeBand
  else if (scheme == 'safeband' && host == 'alert') {
    lat = _toDouble(uri.queryParameters['lat']);
    lng = _toDouble(uri.queryParameters['lng']);
    label = uri.queryParameters['label'];
  }
  // Optional OpenStreetMap support
  else if ((scheme == 'http' || scheme == 'https') &&
      host.contains('openstreetmap.org')) {
    lat = _toDouble(uri.queryParameters['mlat'] ?? uri.queryParameters['lat']);
    lng = _toDouble(
      uri.queryParameters['mlon'] ??
          uri.queryParameters['lon'] ??
          uri.queryParameters['lng'],
    );
    label = uri.queryParameters['label'];
  }
  // Optional Google Maps support
  else if ((scheme == 'http' || scheme == 'https') &&
      (host.contains('google.') || host.contains('maps.google'))) {
    final q = uri.queryParameters['q'] ?? uri.queryParameters['query'];
    final pair = _extractLatLng(q);
    if (pair != null) {
      lat = pair.$1;
      lng = pair.$2;
    }
    label = uri.queryParameters['label'];
  }

  if (lat == null || lng == null) return null;

  return GuardianGeoPoint(
    lat: lat,
    lng: lng,
    label: (label == null || label.trim().isEmpty) ? 'SafeBand' : label.trim(),
  );
}

double? _toDouble(String? value) {
  if (value == null) return null;
  return double.tryParse(value.trim());
}

(double, double)? _extractLatLng(String? text) {
  if (text == null) return null;

  final cleaned = text.trim();
  final match = RegExp(
    r'(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)',
  ).firstMatch(cleaned);

  if (match == null) return null;

  final lat = double.tryParse(match.group(1)!);
  final lng = double.tryParse(match.group(2)!);

  if (lat == null || lng == null) return null;

  return (lat, lng);
}
