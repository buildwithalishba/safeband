import 'dart:convert';

import 'package:http/http.dart' as http;

class GuardianAddressService {
  static const String _userAgent = 'SafeBandFYP/1.0';

  static Future<String?> getEnglishAddress({
    required double lat,
    required double lng,
  }) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'format': 'jsonv2',
      'lat': lat.toString(),
      'lon': lng.toString(),
      'zoom': '18',
      'addressdetails': '1',
      'accept-language': 'en',
    });

    try {
      final response = await http.get(
        uri,
        headers: const {'User-Agent': _userAgent},
      );

      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;

      final displayName = decoded['display_name'];
      if (displayName is String && displayName.trim().isNotEmpty) {
        return displayName.trim();
      }

      return null;
    } catch (_) {
      return null;
    }
  }
}
