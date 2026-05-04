import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../ui/guardian_ui.dart';
import 'guardian_location_link.dart';

class GuardianZone {
  final String id;
  final String name;
  final LatLng center;
  final double radiusMeters;

  const GuardianZone({
    required this.id,
    required this.name,
    required this.center,
    required this.radiusMeters,
  });

  GuardianZone copyWith({
    String? id,
    String? name,
    LatLng? center,
    double? radiusMeters,
  }) {
    return GuardianZone(
      id: id ?? this.id,
      name: name ?? this.name,
      center: center ?? this.center,
      radiusMeters: radiusMeters ?? this.radiusMeters,
    );
  }
}

class GuardianZonesTab extends StatefulWidget {
  final ValueListenable<GuardianGeoPoint?> locationListenable;

  const GuardianZonesTab({super.key, required this.locationListenable});

  @override
  State<GuardianZonesTab> createState() => _GuardianZonesTabState();
}

class _GuardianZonesTabState extends State<GuardianZonesTab> {
  final MapController _mapController = MapController();
  final Distance _distance = const Distance();

  GuardianGeoPoint? _last;
  bool _mapReady = false;

  final List<GuardianZone> _zones = <GuardianZone>[
    const GuardianZone(
      id: 'safe-home',
      name: 'Home Safe Zone',
      center: LatLng(33.5900, 73.0100),
      radiusMeters: 500,
    ),
  ];

  static final LatLng _fallbackCenter = LatLng(24.8607, 67.0011);
  static const double _defaultZoom = 13.4;
  static const double _focusZoom = 15.7;
  static const double _minRadiusMeters = 50;
  static const double _maxRadiusMeters = 5000;

  @override
  void initState() {
    super.initState();
    _last = widget.locationListenable.value;
    widget.locationListenable.addListener(_onLocationChanged);
  }

  @override
  void didUpdateWidget(covariant GuardianZonesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.locationListenable != widget.locationListenable) {
      oldWidget.locationListenable.removeListener(_onLocationChanged);
      widget.locationListenable.addListener(_onLocationChanged);
      _last = widget.locationListenable.value;
    }
  }

  @override
  void dispose() {
    widget.locationListenable.removeListener(_onLocationChanged);
    super.dispose();
  }

  void _onLocationChanged() {
    if (!mounted) return;

    final GuardianGeoPoint? nextLocation = widget.locationListenable.value;

    setState(() {
      _last = nextLocation;
    });

    if (nextLocation == null) return;

    final LatLng victimPoint = LatLng(nextLocation.lat, nextLocation.lng);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_mapReady) return;
      _moveToLatLng(victimPoint, zoom: _focusZoom);
    });
  }

  bool _isValidLatitude(double lat) {
    return lat.isFinite && lat >= -90 && lat <= 90;
  }

  bool _isValidLongitude(double lng) {
    return lng.isFinite && lng >= -180 && lng <= 180;
  }

  bool _isValidRadius(double radius) {
    return radius.isFinite &&
        radius >= _minRadiusMeters &&
        radius <= _maxRadiusMeters;
  }

  bool _isValidZone(GuardianZone zone) {
    return zone.name.trim().isNotEmpty &&
        _isValidLatitude(zone.center.latitude) &&
        _isValidLongitude(zone.center.longitude) &&
        _isValidRadius(zone.radiusMeters);
  }

  List<GuardianZone> get _validZones {
    return _zones.where(_isValidZone).toList(growable: false);
  }

  bool _isInsideZone(GuardianGeoPoint point, GuardianZone zone) {
    if (!_isValidZone(zone)) return false;
    if (!_isValidLatitude(point.lat) || !_isValidLongitude(point.lng)) {
      return false;
    }

    final meters = _distance.as(
      LengthUnit.Meter,
      LatLng(point.lat, point.lng),
      zone.center,
    );

    return meters <= zone.radiusMeters;
  }

  GuardianZone? _currentSafeZone() {
    final point = _last;
    if (point == null) return null;

    for (final zone in _validZones) {
      if (_isInsideZone(point, zone)) {
        return zone;
      }
    }
    return null;
  }

  LatLng _currentMapCenter() {
    if (_last != null &&
        _isValidLatitude(_last!.lat) &&
        _isValidLongitude(_last!.lng)) {
      return LatLng(_last!.lat, _last!.lng);
    }
    return _fallbackCenter;
  }

  void _moveToLatLng(LatLng point, {double zoom = _focusZoom}) {
    if (!_mapReady || !mounted) return;
    if (!_isValidLatitude(point.latitude) ||
        !_isValidLongitude(point.longitude)) {
      return;
    }

    try {
      _mapController.move(point, zoom);
    } catch (_) {
      // ignore
    }
  }

  Future<void> _openSafeZoneDialog({GuardianZone? editingZone}) async {
    final GuardianZone? result = await showDialog<GuardianZone>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (_) {
        return _SafeZoneEditorDialog(
          editingZone: editingZone,
          initialCenter: editingZone?.center ?? _currentMapCenter(),
          minRadiusMeters: _minRadiusMeters,
          maxRadiusMeters: _maxRadiusMeters,
        );
      },
    );

    if (result == null || !mounted) return;

    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;

    setState(() {
      if (editingZone == null) {
        _zones.insert(0, result);
      } else {
        final index = _zones.indexWhere((item) => item.id == editingZone.id);
        if (index != -1) {
          _zones[index] = result;
        }
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _moveToLatLng(result.center);
    });
  }

  void _deleteZone(String id) {
    setState(() {
      _zones.removeWhere((zone) => zone.id == id);
    });
  }

  Widget _buildStatusCard(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    final point = _last;
    final safeZone = _currentSafeZone();

    IconData icon;
    Color color;
    String title;
    String subtitle;

    if (point == null) {
      icon = Icons.hourglass_empty_rounded;
      color = Colors.orange;
      title = 'Waiting for victim location';
      subtitle =
          'As soon as location is received, safe zone status will appear here.';
    } else if (safeZone != null) {
      icon = Icons.verified_user_rounded;
      color = const Color(0xFF22C55E);
      title = 'Victim is inside safe zone';
      subtitle = safeZone.name;
    } else {
      icon = Icons.warning_amber_rounded;
      color = const Color(0xFFEF4444);
      title = 'Victim is outside safe zones';
      subtitle = 'Current location does not match any saved safe zone.';
    }

    return NeonOutline(
      radius: BorderRadius.circular(22),
      stroke: 1,
      child: GlassCard(
        opacity: 0.95,
        borderRadius: BorderRadius.circular(22),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withOpacity(0.12),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: onSurface.withOpacity(0.92),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.4,
                      color: onSurface.withOpacity(0.72),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => _openSafeZoneDialog(),
        icon: const Icon(Icons.add_circle_outline_rounded),
        label: const Text('Add Safe Zone'),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF22C55E),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }

  Widget _buildZoneTile(GuardianZone zone) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    const baseColor = Color(0xFF22C55E);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withOpacity(0.74),
        border: Border.all(color: baseColor.withOpacity(0.18)),
      ),
      child: InkWell(
        onTap: () => _moveToLatLng(zone.center),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0x1F22C55E),
                ),
                child: const Icon(
                  Icons.verified_user_rounded,
                  color: baseColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      zone.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: onSurface.withOpacity(0.92),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Safe Zone • Radius ${zone.radiusMeters.toStringAsFixed(0)} m',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: onSurface.withOpacity(0.68),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Lat ${zone.center.latitude.toStringAsFixed(5)}, Lng ${zone.center.longitude.toStringAsFixed(5)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: onSurface.withOpacity(0.62),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _openSafeZoneDialog(editingZone: zone),
                icon: const Icon(Icons.edit_outlined),
                color: kPrimaryNavy,
              ),
              IconButton(
                onPressed: () => _deleteZone(zone.id),
                icon: const Icon(Icons.delete_outline_rounded),
                color: const Color(0xFFEF4444),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom + 110;
    final currentCenter = _currentMapCenter();
    final validZones = _validZones;

    final zoneCircles = validZones
        .map(
          (zone) => CircleMarker(
            point: zone.center,
            radius: zone.radiusMeters,
            useRadiusInMeter: true,
            color: const Color(0x3322C55E),
            borderColor: const Color(0xFF22C55E),
            borderStrokeWidth: 2.2,
          ),
        )
        .toList(growable: false);

    final zoneMarkers = validZones
        .map(
          (zone) => Marker(
            point: zone.center,
            width: 42,
            height: 42,
            child: Center(
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF22C55E),
                  border: Border.all(color: Colors.white, width: 3),
                ),
                child: const Icon(Icons.check, size: 12, color: Colors.white),
              ),
            ),
          ),
        )
        .toList(growable: false);

    final victimMarkers =
        _last == null ||
            !_isValidLatitude(_last!.lat) ||
            !_isValidLongitude(_last!.lng)
        ? <Marker>[]
        : [
            Marker(
              point: LatLng(_last!.lat, _last!.lng),
              width: 68,
              height: 68,
              child: Center(
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.blue.shade600,
                    border: Border.all(color: Colors.white, width: 5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.blue.withOpacity(0.30),
                        blurRadius: 16,
                        spreadRadius: 3,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ];

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPad),
      children: [
        _buildStatusCard(context),
        const SizedBox(height: 12),
        _buildAddButton(),
        const SizedBox(height: 14),
        NeonOutline(
          radius: BorderRadius.circular(24),
          stroke: 1,
          child: GlassCard(
            opacity: 0.94,
            borderRadius: BorderRadius.circular(24),
            padding: EdgeInsets.zero,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: SizedBox(
                height: 390,
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: currentCenter,
                        initialZoom: _last == null ? _defaultZoom : _focusZoom,
                        onMapReady: () {
                          _mapReady = true;
                        },
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.safeband',
                        ),
                        RichAttributionWidget(
                          attributions: const [
                            TextSourceAttribution('OpenStreetMap contributors'),
                          ],
                        ),
                        if (zoneCircles.isNotEmpty)
                          CircleLayer(
                            circles: zoneCircles,
                            optimizeRadiusInMeters: true,
                          ),
                        MarkerLayer(
                          markers: [...zoneMarkers, ...victimMarkers],
                        ),
                      ],
                    ),
                    Positioned(
                      left: 14,
                      top: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.94),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: kPrimaryNavy.withOpacity(0.08),
                          ),
                        ),
                        child: Text(
                          'Safe Zones',
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withOpacity(0.84),
                              ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 14,
                      bottom: 14,
                      child: Material(
                        color: Colors.white.withOpacity(0.95),
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          onTap: () => _moveToLatLng(currentCenter),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: kPrimaryNavy.withOpacity(0.08),
                              ),
                            ),
                            child: const Icon(
                              Icons.my_location_rounded,
                              color: kPrimaryNavy,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        NeonOutline(
          radius: BorderRadius.circular(22),
          stroke: 1,
          child: GlassCard(
            opacity: 0.96,
            borderRadius: BorderRadius.circular(22),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Saved safe zones',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withOpacity(0.92),
                  ),
                ),
                const SizedBox(height: 14),
                if (_zones.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: Colors.white.withOpacity(0.70),
                      border: Border.all(color: kPrimaryNavy.withOpacity(0.08)),
                    ),
                    child: Text(
                      'No safe zones saved yet. Add a safe zone to start monitoring.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        height: 1.5,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withOpacity(0.74),
                      ),
                    ),
                  )
                else
                  ..._zones.map(_buildZoneTile),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SafeZoneEditorDialog extends StatefulWidget {
  final GuardianZone? editingZone;
  final LatLng initialCenter;
  final double minRadiusMeters;
  final double maxRadiusMeters;

  const _SafeZoneEditorDialog({
    required this.editingZone,
    required this.initialCenter,
    required this.minRadiusMeters,
    required this.maxRadiusMeters,
  });

  @override
  State<_SafeZoneEditorDialog> createState() => _SafeZoneEditorDialogState();
}

class _SafeZoneEditorDialogState extends State<_SafeZoneEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _latController;
  late final TextEditingController _lngController;
  late final TextEditingController _radiusController;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(
      text: widget.editingZone?.name ?? 'My Safe Zone',
    );

    _latController = TextEditingController(
      text: widget.initialCenter.latitude.toStringAsFixed(6),
    );

    _lngController = TextEditingController(
      text: widget.initialCenter.longitude.toStringAsFixed(6),
    );

    _radiusController = TextEditingController(
      text: widget.editingZone?.radiusMeters.toStringAsFixed(0) ?? '300',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _latController.dispose();
    _lngController.dispose();
    _radiusController.dispose();
    super.dispose();
  }

  double? _parseInputNumber(String? value) {
    final normalized = (value ?? '').trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  bool _isValidLatitude(double lat) {
    return lat.isFinite && lat >= -90 && lat <= 90;
  }

  bool _isValidLongitude(double lng) {
    return lng.isFinite && lng >= -180 && lng <= 180;
  }

  bool _isValidRadius(double radius) {
    return radius.isFinite &&
        radius >= widget.minRadiusMeters &&
        radius <= widget.maxRadiusMeters;
  }

  void _submit() {
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final lat = _parseInputNumber(_latController.text);
    final lng = _parseInputNumber(_lngController.text);
    final radius = _parseInputNumber(_radiusController.text);
    final name = _nameController.text.trim();

    if (lat == null ||
        lng == null ||
        radius == null ||
        !_isValidLatitude(lat) ||
        !_isValidLongitude(lng) ||
        !_isValidRadius(radius) ||
        name.isEmpty) {
      return;
    }

    final zone = GuardianZone(
      id:
          widget.editingZone?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      center: LatLng(lat, lng),
      radiusMeters: radius,
    );

    Navigator.of(context).pop(zone);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(
        widget.editingZone == null ? 'Add Safe Zone' : 'Edit Safe Zone',
        style: const TextStyle(fontWeight: FontWeight.w900),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Zone Name',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) {
                    return 'Zone name is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _latController,
                textInputAction: TextInputAction.next,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Latitude',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final lat = _parseInputNumber(value);
                  if (lat == null || !_isValidLatitude(lat)) {
                    return 'Enter valid latitude';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _lngController,
                textInputAction: TextInputAction.next,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Longitude',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final lng = _parseInputNumber(value);
                  if (lng == null || !_isValidLongitude(lng)) {
                    return 'Enter valid longitude';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _radiusController,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Radius in meters',
                  border: const OutlineInputBorder(),
                  helperText:
                      'Allowed range: ${widget.minRadiusMeters.toStringAsFixed(0)} to ${widget.maxRadiusMeters.toStringAsFixed(0)} meters',
                ),
                validator: (value) {
                  final radius = _parseInputNumber(value);
                  if (radius == null || !_isValidRadius(radius)) {
                    return 'Radius must be between ${widget.minRadiusMeters.toStringAsFixed(0)} and ${widget.maxRadiusMeters.toStringAsFixed(0)}';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.editingZone == null ? 'Add' : 'Save'),
        ),
      ],
    );
  }
}
