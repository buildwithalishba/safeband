import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'auth_screen.dart';
import 'tabs/guardian_alerts_tab.dart';
import 'tabs/guardian_history_service.dart';
import 'tabs/guardian_history_tab.dart';
import 'tabs/guardian_location_link.dart';
import 'tabs/guardian_monitoring_tab.dart';
import 'tabs/guardian_realtime_alerts_tab.dart';
import 'tabs/guardian_zones_tab.dart';
import 'ui/guardian_ui.dart';
import 'services/guardian_notification_service.dart';

class GuardianDashboard extends StatefulWidget {
  const GuardianDashboard({super.key});

  @override
  State<GuardianDashboard> createState() => _GuardianDashboardState();
}

class _GuardianDashboardState extends State<GuardianDashboard> {
  int index = 0;
  late final PageController _page;

  static const List<String> _titles = <String>[
    "Monitor",
    "Contacts",
    "Alerts",
    "History",
    "Zones",
  ];

  static const List<IconData> _headerIcons = <IconData>[
    Icons.location_on_rounded,
    Icons.contacts_rounded,
    Icons.notifications_active_rounded,
    Icons.history_rounded,
    Icons.shield_rounded,
  ];

  final ValueNotifier<GuardianGeoPoint?> _incomingLocation =
      ValueNotifier<GuardianGeoPoint?>(null);

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSub;
  StreamSubscription<DatabaseEvent>? _realtimeAlertSub;

  String? _lastHandledLink;
  String? _lastRealtimeLocationKey;

  @override
  void initState() {
    super.initState();
    _page = PageController(initialPage: index);
    GuardianNotificationService.init();
    _initDeepLinks();
    _initRealtimeAlertLocationListener();
  }

  Future<void> _initDeepLinks() async {
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        await _handleIncomingUri(initialUri);
      }
    } catch (_) {}

    _linkSub = _appLinks.uriLinkStream.listen((uri) {
      unawaited(_handleIncomingUri(uri));
    }, onError: (_) {});
  }

  Future<void> _handleIncomingUri(Uri uri) async {
    final rawLink = uri.toString();

    if (_lastHandledLink == rawLink) {
      return;
    }

    final loc = parseGuardianLocationUri(uri);
    if (loc == null) return;

    _lastHandledLink = rawLink;

    _incomingLocation.value = loc;

    if (mounted && index != 0) {
      setState(() => index = 0);
      _page.jumpToPage(0);
    }

    final guardianId = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (guardianId.isEmpty) return;

    final victimId = (uri.queryParameters['victimId'] ?? '').trim();

    try {
      await GuardianHistoryService().saveOpenedSmsLink(
        guardianId: guardianId,
        victimId: victimId,
        rawLink: rawLink,
        smsText: '',
        lat: loc.lat,
        lng: loc.lng,
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _realtimeAlertSub?.cancel();
    _incomingLocation.dispose();
    _page.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (route) => false,
    );
  }

  void _goTo(int i) {
    if (i == index) return;
    setState(() => index = i);
    _page.animateToPage(
      i,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutQuart,
    );
  }

  String _guardianEmail() {
    final email = FirebaseAuth.instance.currentUser?.email?.trim() ?? '';
    if (email.isNotEmpty) return email;
    return 'guardian@safeband.com';
  }

  Future<String> _guardianPhoneKey() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null || uid.isEmpty) {
      throw Exception('Guardian login required.');
    }

    final snapshot = await FirebaseDatabase.instance
        .ref('users/$uid/phoneKey')
        .get();

    final phoneKey = snapshot.value?.toString().trim() ?? '';

    if (phoneKey.isEmpty) {
      throw Exception('Guardian phoneKey not found.');
    }

    return phoneKey;
  }

  Future<void> _initRealtimeAlertLocationListener() async {
    try {
      final guardianKey = await _guardianPhoneKey();

      if (guardianKey.trim().isEmpty) {
        return;
      }

      final DatabaseReference ref = FirebaseDatabase.instance.ref(
        'guardian_alerts/$guardianKey',
      );

      _realtimeAlertSub?.cancel();

      _realtimeAlertSub = ref.onValue.listen((DatabaseEvent event) {
        final Object? raw = event.snapshot.value;

        if (raw == null || raw is! Map) {
          return;
        }

        final List<_DashboardAlertLocation> locations =
            <_DashboardAlertLocation>[];

        raw.forEach((key, value) {
          if (value is! Map) return;

          final Map<dynamic, dynamic> map = Map<dynamic, dynamic>.from(value);

          final double lat = _toDouble(map['lat']);
          final double lng = _toDouble(map['lng']);
          final int createdAt = _toInt(map['createdAt']);
          final String status = (map['status'] ?? 'active').toString();

          if (!_isValidLatLng(lat, lng)) {
            return;
          }

          locations.add(
            _DashboardAlertLocation(
              alertId: key.toString(),
              lat: lat,
              lng: lng,
              createdAt: createdAt,
              status: status,
              label: (map['locationLabel'] ?? 'Victim SOS Location').toString(),
              victimEmail: (map['victimEmail'] ?? 'Victim').toString(),
            ),
          );
        });

        if (locations.isEmpty) {
          return;
        }

        locations.sort((a, b) => b.createdAt.compareTo(a.createdAt));

        final _DashboardAlertLocation latest = locations.first;

        final String uniqueKey =
            '${latest.alertId}_${latest.lat}_${latest.lng}_${latest.createdAt}_${latest.status}';

        if (_lastRealtimeLocationKey == uniqueKey) {
          return;
        }

        _lastRealtimeLocationKey = uniqueKey;

        _incomingLocation.value = GuardianGeoPoint(
          lat: latest.lat,
          lng: latest.lng,
          label: latest.label,
        );
        if (latest.status == 'active') {
          GuardianNotificationService.showSosAlertNotification(
            victimName: latest.victimEmail,
            locationLabel: latest.label,
          );
        }

        if (!mounted) return;

        if (latest.status == 'active') {
          setState(() {
            index = 0;
          });

          if (_page.hasClients) {
            _page.animateToPage(
              0,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
            );
          }
        }
      }, onError: (_) {});
    } catch (_) {}
  }

  bool _isValidLatLng(double lat, double lng) {
    return lat.isFinite &&
        lng.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180 &&
        !(lat == 0.0 && lng == 0.0);
  }

  double _toDouble(dynamic value) {
    if (value is double) return value;
    if (value is int) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0.0;
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: safeBandTheme(),
      child: SafeBandBackground(
        child: Scaffold(
          body: Column(
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: _GuardianTopHeader(
                    title: _titles[index],
                    subtitle: _guardianEmail(),
                    icon: _headerIcons[index],
                    onLogout: _logout,
                  ),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _page,
                  onPageChanged: (i) => setState(() => index = i),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    GuardianMonitoringTab(
                      locationListenable: _incomingLocation,
                    ),
                    const GuardianAlertsTab(),
                    FutureBuilder<String>(
                      future: _guardianPhoneKey(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        if (snapshot.hasError) {
                          return Center(child: Text(snapshot.error.toString()));
                        }

                        return GuardianRealtimeAlertsTab(
                          guardianPhone: snapshot.data!,
                          onOpenLocationInApp: (lat, lng, label) {
                            _incomingLocation.value = GuardianGeoPoint(
                              lat: lat,
                              lng: lng,
                              label: label,
                            );

                            setState(() {
                              index = 0;
                            });

                            if (_page.hasClients) {
                              _page.animateToPage(
                                0,
                                duration: const Duration(milliseconds: 350),
                                curve: Curves.easeOutCubic,
                              );
                            }
                          },
                        );
                      },
                    ),
                    const GuardianHistoryTab(),
                    GuardianZonesTab(locationListenable: _incomingLocation),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: _PremiumPillBottomNav(
                currentIndex: index,
                onSelect: _goTo,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuardianTopHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onLogout;

  const _GuardianTopHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return NeonOutline(
      radius: BorderRadius.circular(22),
      stroke: 1,
      child: GlassCard(
        opacity: 0.92,
        borderRadius: BorderRadius.circular(22),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) =>
                  switcherTransition(child, animation),
              child: Container(
                key: ValueKey<String>('header_icon_$title'),
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      kPrimaryNavy,
                      const Color.fromARGB(255, 67, 104, 197).withOpacity(0.95),
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color.fromARGB(
                        255,
                        91,
                        146,
                        255,
                      ).withOpacity(0.18),
                      blurRadius: 18,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 24),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) =>
                    switcherTransition(child, animation),
                child: Column(
                  key: ValueKey<String>('header_text_$title'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: onSurface.withOpacity(0.92),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: onSurface.withOpacity(0.62),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: "Logout",
              onPressed: onLogout,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
              icon: Icon(
                Icons.logout_rounded,
                color: const Color.fromARGB(255, 32, 32, 87).withOpacity(0.92),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItemData {
  final String label;
  final IconData icon;

  const _NavItemData({required this.label, required this.icon});
}

class _DashboardAlertLocation {
  final String alertId;
  final double lat;
  final double lng;
  final int createdAt;
  final String status;
  final String label;
  final String victimEmail;

  const _DashboardAlertLocation({
    required this.alertId,
    required this.lat,
    required this.lng,
    required this.createdAt,
    required this.status,
    required this.label,
    required this.victimEmail,
  });
}

class _PremiumPillBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;

  const _PremiumPillBottomNav({
    required this.currentIndex,
    required this.onSelect,
  });

  static const _items = <_NavItemData>[
    _NavItemData(label: "Monitor", icon: Icons.location_on_outlined),
    _NavItemData(label: "Contacts", icon: Icons.contacts_outlined),
    _NavItemData(label: "Alerts", icon: Icons.notifications_active_outlined),
    _NavItemData(label: "History", icon: Icons.history),
    _NavItemData(label: "Zones", icon: Icons.shield_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return NeonOutline(
      radius: BorderRadius.circular(28),
      stroke: 1,
      child: GlassCard(
        opacity: 0.94,
        borderRadius: BorderRadius.circular(28),
        padding: const EdgeInsets.all(10),
        child: SizedBox(
          height: 72,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itemCount = _items.length;
              final itemWidth = constraints.maxWidth / itemCount;

              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    left: currentIndex * itemWidth,
                    top: 4,
                    bottom: 4,
                    width: itemWidth,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              const Color.fromARGB(255, 32, 67, 87),
                              const Color.fromARGB(
                                255,
                                67,
                                104,
                                197,
                              ).withOpacity(0.95),
                            ],
                          ),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.22),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color.fromARGB(
                                255,
                                91,
                                146,
                                255,
                              ).withOpacity(0.18),
                              blurRadius: 18,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: List.generate(itemCount, (i) {
                      final selected = i == currentIndex;
                      final data = _items[i];

                      return Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => onSelect(i),
                          child: SizedBox(
                            height: double.infinity,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  data.icon,
                                  size: 22,
                                  color: selected
                                      ? Colors.white
                                      : onSurface.withOpacity(0.74),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  data.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.w900,
                                        color: selected
                                            ? Colors.white
                                            : onSurface.withOpacity(0.66),
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
