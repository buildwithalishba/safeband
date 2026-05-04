import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import 'victim_models.dart';

class VictimTrackingTab extends StatefulWidget {
  final String initialLocation;
  final bool initialSharingLocation;
  final DateTime initialLastUpdated;
  final bool initialInsideSafeZone;
  final ValueChanged<TrackingScreenResult> onChanged;

  const VictimTrackingTab({
    super.key,
    required this.initialLocation,
    required this.initialSharingLocation,
    required this.initialLastUpdated,
    required this.initialInsideSafeZone,
    required this.onChanged,
  });

  @override
  State<VictimTrackingTab> createState() => _VictimTrackingTabState();
}

class _VictimTrackingTabState extends State<VictimTrackingTab> {
  late String _location;
  late bool _sharingLocation;
  late DateTime _lastUpdated;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _location = widget.initialLocation;
    _sharingLocation = widget.initialSharingLocation;
    _lastUpdated = widget.initialLastUpdated;
    _refreshLocation();
  }

  void _notifyParent() {
    widget.onChanged(
      TrackingScreenResult(
        location: _location,
        sharingLocation: _sharingLocation,
        lastUpdated: _lastUpdated,
        isInsideSafeZone: true,
      ),
    );
  }

  Future<void> _refreshLocation() async {
    if (_loading) return;

    setState(() {
      _loading = true;
    });

    try {
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          _location = 'Location permission denied';
          _lastUpdated = DateTime.now();
          _loading = false;
        });
        _notifyParent();
        return;
      }

      final Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      String locationText = 'Location found';

      if (placemarks.isNotEmpty) {
        final place = placemarks.first;

        final parts =
            [
                  place.subLocality,
                  place.locality,
                  place.administrativeArea,
                  place.country,
                ]
                .whereType<String>()
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toSet()
                .toList();

        if (parts.isNotEmpty) {
          locationText = parts.join(', ');
        }
      }

      if (!mounted) return;

      setState(() {
        _location = locationText;
        _lastUpdated = DateTime.now();
        _loading = false;
      });

      _notifyParent();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _location = 'Unable to fetch location';
        _lastUpdated = DateTime.now();
        _loading = false;
      });

      _notifyParent();
    }
  }

  String _formatTime(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final suffix = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $suffix';
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFDDE4FF)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on_rounded,
                size: 42,
                color: Color(0xFF00897B),
              ),
              const SizedBox(height: 14),
              const Text(
                'Current Location',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.black54,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _location,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Updated at ${_formatTime(_lastUpdated)}',
                style: const TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SwitchListTile(
          value: _sharingLocation,
          activeThumbColor: const Color(0xFF00897B),
          title: const Text(
            'Share live location',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            _sharingLocation
                ? 'Location sharing is enabled'
                : 'Location sharing is disabled',
          ),
          onChanged: (value) {
            setState(() {
              _sharingLocation = value;
              _lastUpdated = DateTime.now();
            });
            _notifyParent();
          },
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _loading ? null : _refreshLocation,
          icon: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded),
          label: Text(_loading ? 'Refreshing...' : 'Refresh Location'),
        ),
      ],
    );
  }
}
