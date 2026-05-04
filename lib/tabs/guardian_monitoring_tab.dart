import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/guardian_address_service.dart';
import '../ui/guardian_ui.dart';
import 'guardian_location_link.dart';

class GuardianMonitoringTab extends StatefulWidget {
  final ValueListenable<GuardianGeoPoint?> locationListenable;

  const GuardianMonitoringTab({super.key, required this.locationListenable});

  @override
  State<GuardianMonitoringTab> createState() => _GuardianMonitoringTabState();
}

class _GuardianMonitoringTabState extends State<GuardianMonitoringTab>
    with AutomaticKeepAliveClientMixin {
  final MapController _mapController = MapController();
  final Distance _distance = const Distance();

  GuardianGeoPoint? _last;
  bool _mapReady = false;

  final List<LatLng> _routePoints = <LatLng>[];

  static const double _minimumTrailDistanceMeters = 5;

  String? _englishAddress;
  bool _loadingAddress = false;
  int _addressRequestId = 0;

  static final LatLng _fallbackCenter = LatLng(24.8607, 67.0011);
  static const double _targetZoom = 17.2;

  @override
  bool get wantKeepAlive => true;

  bool _isValidLatitude(double lat) {
    return lat.isFinite && lat >= -90 && lat <= 90;
  }

  bool _isValidLongitude(double lng) {
    return lng.isFinite && lng >= -180 && lng <= 180;
  }

  bool _isValidLocation(GuardianGeoPoint loc) {
    return _isValidLatitude(loc.lat) &&
        _isValidLongitude(loc.lng) &&
        !(loc.lat == 0.0 && loc.lng == 0.0);
  }

  void _addPointToTrail(GuardianGeoPoint? loc) {
    if (loc == null) return;
    if (!_isValidLocation(loc)) return;

    final LatLng point = LatLng(loc.lat, loc.lng);

    if (_routePoints.isEmpty) {
      setState(() {
        _routePoints.add(point);
      });
      return;
    }

    final LatLng lastPoint = _routePoints.last;

    final double distanceMeters = _distance.as(
      LengthUnit.Meter,
      lastPoint,
      point,
    );

    if (distanceMeters < _minimumTrailDistanceMeters) {
      return;
    }

    setState(() {
      _routePoints.add(point);
    });
  }

  void _clearTrail() {
    setState(() {
      _routePoints.clear();

      final loc = _last;
      if (loc != null && _isValidLocation(loc)) {
        _routePoints.add(LatLng(loc.lat, loc.lng));
      }
    });
  }

  @override
  @override
  void initState() {
    super.initState();
    _last = widget.locationListenable.value;
    widget.locationListenable.addListener(_onLocationChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyLocation(_last, move: false);
      _addPointToTrail(_last);
    });
  }

  @override
  void didUpdateWidget(covariant GuardianMonitoringTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.locationListenable != widget.locationListenable) {
      oldWidget.locationListenable.removeListener(_onLocationChanged);
      widget.locationListenable.addListener(_onLocationChanged);
      _last = widget.locationListenable.value;
      _applyLocation(_last, move: false);
    }
  }

  @override
  void dispose() {
    widget.locationListenable.removeListener(_onLocationChanged);
    super.dispose();
  }

  void _onLocationChanged() {
    _applyLocation(widget.locationListenable.value, move: true);
  }

  Future<void> _applyLocation(
    GuardianGeoPoint? loc, {
    required bool move,
  }) async {
    if (!mounted) return;

    setState(() {
      _last = loc;
      if (loc == null) {
        _englishAddress = null;
        _loadingAddress = false;
      } else {
        _loadingAddress = true;
      }
    });

    if (loc != null) {
      _fetchEnglishAddress(loc);
      _addPointToTrail(loc);
    }

    if (loc == null || !move) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_mapReady) return;
      _mapController.move(LatLng(loc.lat, loc.lng), _targetZoom);
    });
  }

  Future<void> _fetchEnglishAddress(GuardianGeoPoint loc) async {
    final requestId = ++_addressRequestId;

    final result = await GuardianAddressService.getEnglishAddress(
      lat: loc.lat,
      lng: loc.lng,
    );

    if (!mounted || requestId != _addressRequestId) return;

    setState(() {
      _englishAddress = result;
      _loadingAddress = false;
    });
  }

  void _recenterToVictim() {
    final loc = _last;
    if (!_mapReady || loc == null) return;
    _mapController.move(LatLng(loc.lat, loc.lng), _targetZoom);
  }

  String _deviceLabel() {
    final label = _last?.label?.trim();
    if (label != null && label.isNotEmpty) return label;
    return 'SafeBand';
  }

  Widget _buildStatCard({
    required BuildContext context,
    required String title,
    required String value,
  }) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withOpacity(0.72),
        border: Border.all(color: Colors.white.withOpacity(0.60)),
        boxShadow: [
          BoxShadow(
            color: kPrimaryNavy.withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: onSurface.withOpacity(0.62),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w900,
              color: onSurface.withOpacity(0.90),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyMapState(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: Colors.white.withOpacity(0.03),
          child: Center(
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 290),
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 34),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: Colors.white,
                border: Border.all(color: const Color(0xFFE7EDF6)),
                boxShadow: [
                  BoxShadow(
                    color: kPrimaryNavy.withOpacity(0.08),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: kPrimaryNavy.withOpacity(0.10),
                    ),
                    child: const Icon(
                      Icons.markunread_mailbox_rounded,
                      size: 28,
                      color: kPrimaryNavy,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'No alert link received yet',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: onSurface.withOpacity(0.90),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'As soon as the SafeBand SMS alert link is opened, the victim location will automatically appear here on the monitoring map for the guardian.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      height: 1.55,
                      color: onSurface.withOpacity(0.72),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackgroundGlow({required double size, required Color color}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withOpacity(0.28),
            color.withOpacity(0.10),
            Colors.transparent,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final bottomPad = MediaQuery.of(context).padding.bottom + 110;
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    final currentCenter = _last == null
        ? _fallbackCenter
        : LatLng(_last!.lat, _last!.lng);

    final markerWidgets = _last == null
        ? <Marker>[]
        : [
            Marker(
              point: currentCenter,
              width: 64,
              height: 64,
              child: Center(
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.red.shade600,
                    border: Border.all(color: Colors.white, width: 5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.red.withOpacity(0.30),
                        blurRadius: 18,
                        spreadRadius: 3,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ];

    final circles = _last == null
        ? <CircleMarker>[]
        : [
            CircleMarker(
              point: currentCenter,
              radius: 26,
              color: Colors.red.withOpacity(0.12),
              borderColor: Colors.red.withOpacity(0.35),
              borderStrokeWidth: 2,
            ),
          ];

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF6FAFF), Color(0xFFEAF4FF), Color(0xFFF9FCFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -40,
            right: -50,
            child: _buildBackgroundGlow(
              size: 220,
              color: const Color(0xFF7FB7FF),
            ),
          ),
          Positioned(
            top: 220,
            left: -70,
            child: _buildBackgroundGlow(
              size: 240,
              color: const Color(0xFF9ED8FF),
            ),
          ),
          Positioned(
            bottom: 40,
            right: -60,
            child: _buildBackgroundGlow(
              size: 220,
              color: const Color(0xFF90A8FF),
            ),
          ),
          ListView(
            padding: EdgeInsets.fromLTRB(16, 18, 16, bottomPad),
            children: [
              NeonOutline(
                radius: BorderRadius.circular(24),
                stroke: 1,
                child: GlassCard(
                  opacity: 0.92,
                  borderRadius: BorderRadius.circular(24),
                  padding: EdgeInsets.zero,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: SizedBox(
                      height: 430,
                      child: Stack(
                        children: [
                          FlutterMap(
                            mapController: _mapController,
                            options: MapOptions(
                              initialCenter: currentCenter,
                              initialZoom: _last == null ? 13.2 : _targetZoom,
                              keepAlive: true,
                              onMapReady: () {
                                _mapReady = true;
                                final loc = _last;
                                if (loc != null) {
                                  _mapController.move(
                                    LatLng(loc.lat, loc.lng),
                                    _targetZoom,
                                  );
                                }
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
                                  TextSourceAttribution(
                                    'OpenStreetMap contributors',
                                  ),
                                ],
                              ),

                              if (_routePoints.length >= 2)
                                PolylineLayer(
                                  polylines: [
                                    Polyline(
                                      points: _routePoints,
                                      strokeWidth: 5,
                                      color: Colors.redAccent.withOpacity(0.85),
                                    ),
                                  ],
                                ),

                              if (circles.isNotEmpty)
                                CircleLayer(circles: circles),

                              MarkerLayer(
                                markers: [
                                  if (_routePoints.isNotEmpty)
                                    Marker(
                                      point: _routePoints.first,
                                      width: 46,
                                      height: 46,
                                      child: Center(
                                        child: Container(
                                          width: 18,
                                          height: 18,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: const Color(0xFF22C55E),
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 4,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(
                                                  0xFF22C55E,
                                                ).withOpacity(0.35),
                                                blurRadius: 12,
                                                spreadRadius: 2,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ...markerWidgets,
                                ],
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
                                color: Colors.white.withOpacity(0.90),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: kPrimaryNavy.withOpacity(0.08),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.shield_outlined,
                                    size: 16,
                                    color: kPrimaryNavy,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _deviceLabel(),
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: onSurface.withOpacity(0.86),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: 14,
                            bottom: 14,
                            child: Material(
                              color: Colors.white.withOpacity(0.94),
                              borderRadius: BorderRadius.circular(16),
                              child: InkWell(
                                onTap: _routePoints.length <= 1
                                    ? null
                                    : _clearTrail,
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  height: 52,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: kPrimaryNavy.withOpacity(0.08),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.cleaning_services_rounded,
                                        size: 18,
                                        color: _routePoints.length <= 1
                                            ? Colors.grey.shade400
                                            : kPrimaryNavy,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Clear Trail',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: _routePoints.length <= 1
                                              ? Colors.grey.shade400
                                              : kPrimaryNavy,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 14,
                            bottom: 14,
                            child: Material(
                              color: Colors.white.withOpacity(0.94),
                              borderRadius: BorderRadius.circular(16),
                              child: InkWell(
                                onTap: _last == null ? null : _recenterToVictim,
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: kPrimaryNavy.withOpacity(0.08),
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.my_location_rounded,
                                    color: _last == null
                                        ? Colors.grey.shade400
                                        : kPrimaryNavy,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 14,
                            bottom: 14,
                            child: Material(
                              color: Colors.white.withOpacity(0.94),
                              borderRadius: BorderRadius.circular(16),
                              child: InkWell(
                                onTap: _routePoints.length <= 1
                                    ? null
                                    : _clearTrail,
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  height: 52,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: kPrimaryNavy.withOpacity(0.08),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.cleaning_services_rounded,
                                        size: 18,
                                        color: _routePoints.length <= 1
                                            ? Colors.grey.shade400
                                            : kPrimaryNavy,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Clear Trail',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: _routePoints.length <= 1
                                              ? Colors.grey.shade400
                                              : kPrimaryNavy,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_last == null) _buildEmptyMapState(context),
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
                  opacity: 0.94,
                  borderRadius: BorderRadius.circular(22),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Current location details",
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: onSurface.withOpacity(0.92),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _buildStatCard(
                              context: context,
                              title: 'Latitude',
                              value: _last == null
                                  ? '--'
                                  : _last!.lat.toStringAsFixed(6),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildStatCard(
                              context: context,
                              title: 'Longitude',
                              value: _last == null
                                  ? '--'
                                  : _last!.lng.toStringAsFixed(6),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          color: Colors.white.withOpacity(0.72),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.60),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: kPrimaryNavy.withOpacity(0.05),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.location_on_outlined,
                                size: 20,
                                color: kPrimaryNavy,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _last == null
                                    ? "Waiting for location..."
                                    : _loadingAddress
                                    ? "Fetching English address..."
                                    : (_englishAddress ??
                                          "Address not available"),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  height: 1.45,
                                  color: onSurface.withOpacity(0.80),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
