import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'auth_screen.dart';
import './Victim_Tabs/victim_activity_tab.dart';
import './Victim_Tabs/victim_guardians_tab.dart';
import './Victim_Tabs/victim_home_tab.dart';
import './Victim_Tabs/victim_models.dart';
import './Victim_Tabs/victim_recording_tab.dart';
import './Victim_Tabs/victim_sos_service.dart';
import './Victim_Tabs/victim_tracking_tab.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import './Victim_Tabs/victim_widgets.dart';

class VictimDashboard extends StatefulWidget {
  const VictimDashboard({super.key});

  @override
  State<VictimDashboard> createState() => _VictimDashboardState();
}

class _VictimDashboardState extends State<VictimDashboard> {
  int _currentIndex = 0;
  late final PageController _pageController;

  final VictimSosService _sosService = VictimSosService();
  final VictimRecordingService _recordingService = VictimRecordingService();

  bool _emergencyActive = false;
  bool _sharingLocation = true;
  bool _isInsideSafeZone = true;
  bool _isSendingSos = false;

  String _currentLocation = 'Fetching location...';
  DateTime? _lastAlertTime;
  DateTime _lastLocationUpdate = DateTime.now();
  String? _activeAlertId;

  final List<GuardianModel> _guardians = <GuardianModel>[];

  final List<ActivityModel> _activities = <ActivityModel>[
    ActivityModel(
      title: 'Safety monitoring active',
      subtitle: 'Your dashboard is ready for emergency response',
      icon: Icons.shield_rounded,
      color: const Color(0xFF1565C0),
      time: DateTime.now(),
    ),
  ];

  final List<String> _titles = const <String>[
    'Home',
    'Tracking',
    'Recorder',
    'Guardians',
    'Activity',
  ];

  final List<IconData> _headerIcons = const <IconData>[
    Icons.home_rounded,
    Icons.location_on_rounded,
    Icons.mic_rounded,
    Icons.people_alt_rounded,
    Icons.history_rounded,
  ];

  @override
  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
    _loadCurrentLocation();
  }

  @override
  @override
  void dispose() {
    _recordingService.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _currentLocation = 'Location permission denied';
        });
        return;
      }

      final Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      final Placemark place = placemarks.first;

      final String locationText =
          [
                place.subLocality,
                place.locality,
                place.administrativeArea,
                place.country,
              ]
              .whereType<String>()
              .map((value) => value.trim())
              .where((value) => value.isNotEmpty)
              .toSet()
              .join(', ');

      if (!mounted) return;

      setState(() {
        _currentLocation = locationText.isNotEmpty
            ? locationText
            : 'Location found';
        _lastLocationUpdate = DateTime.now();
      });
    } catch (e) {
      debugPrint('LOCATION ERROR: $e');

      if (!mounted) return;

      setState(() {
        _currentLocation = 'Unable to fetch location';
      });
    }
  }

  Future<void> _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();

    if (!context.mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
  }

  void _showMessage(String message, {Color? color}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color ?? Colors.black87,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _addActivity({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    if (!mounted) return;

    setState(() {
      _activities.insert(
        0,
        ActivityModel(
          title: title,
          subtitle: subtitle,
          icon: icon,
          color: color,
          time: DateTime.now(),
        ),
      );
    });
  }

  void _addActivityModel(ActivityModel activity) {
    if (!mounted) return;

    setState(() {
      _activities.insert(0, activity);
    });
  }

  void _goTo(int index) {
    if (index < 0 || index >= _titles.length) return;
    if (index == _currentIndex) return;

    setState(() {
      _currentIndex = index;
    });

    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _handleSosTap() async {
    if (_isSendingSos) return;

    if (_emergencyActive) {
      final bool? confirmStop = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text('Mark Safe?'),
          content: const Text(
            'Emergency mode is active. Do you want to stop SOS and mark yourself safe?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2E7D32),
                foregroundColor: Colors.white,
              ),
              child: const Text('Mark Safe'),
            ),
          ],
        ),
      );

      if (confirmStop == true) {
        await _markSafe();
      }

      return;
    }

    final bool? shouldSend = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const SosCountdownDialog(initialSeconds: 3),
    );

    if (shouldSend == true) {
      await _activateSos();
    }
  }

  Future<List<GuardianModel>> _loadGuardiansFromDatabase() async {
    final String? uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      throw Exception('User not logged in');
    }

    final DatabaseReference guardiansRef = FirebaseDatabase.instance.ref(
      'victims/$uid/guardians',
    );

    final DataSnapshot snapshot = await guardiansRef.get();

    if (!snapshot.exists || snapshot.value == null) {
      return <GuardianModel>[];
    }

    final Map<dynamic, dynamic> data = snapshot.value as Map<dynamic, dynamic>;

    return data.entries.map((entry) {
      return GuardianModel.fromMap(
        entry.key.toString(),
        entry.value as Map<dynamic, dynamic>,
      );
    }).toList();
  }

  Future<void> _recordSosAudio(String alertId) async {
    try {
      _addActivity(
        title: 'SOS recording started',
        subtitle: 'Audio evidence is being recorded',
        icon: Icons.mic_rounded,
        color: const Color(0xFFD32F2F),
      );

      await _recordingService.recordForSosAndSaveLocal(
        alertId: alertId,
        duration: const Duration(minutes: 1),
      );

      if (!mounted) return;

      _addActivity(
        title: 'SOS recording saved',
        subtitle: 'Audio evidence saved on victim device',
        icon: Icons.save_rounded,
        color: const Color(0xFF2E7D32),
      );

      _showMessage(
        'SOS recording saved locally.',
        color: const Color(0xFF2E7D32),
      );
    } catch (e) {
      if (!mounted) return;
      _showMessage(_readableError(e), color: const Color(0xFFD32F2F));
    }
  }

  Future<void> _activateSos() async {
    if (_isSendingSos) return;

    setState(() {
      _isSendingSos = true;
    });

    try {
      final List<GuardianModel> guardians = await _loadGuardiansFromDatabase();

      if (guardians.isEmpty) {
        throw Exception('Please add at least 1 guardian before sending SOS.');
      }

      final SosActivationResult result = await _sosService.activateSos(
        guardians: guardians,
        locationLabel: _currentLocation,
      );

      if (!mounted) return;

      setState(() {
        _guardians
          ..clear()
          ..addAll(guardians);

        _emergencyActive = true;
        _sharingLocation = true;
        _lastAlertTime = result.createdAt;
        _lastLocationUpdate = result.createdAt;
        _isInsideSafeZone = false;
        _activeAlertId = result.alertId;
      });
      _recordSosAudio(result.alertId);
      _addActivity(
        title: 'SOS alert sent',
        subtitle: 'Realtime Database updated and guardians notified',
        icon: Icons.warning_amber_rounded,
        color: const Color(0xFFD32F2F),
      );

      _showMessage(
        'SOS activated successfully. Location shared with guardians.',
        color: const Color(0xFFD32F2F),
      );

      _showSosActivatedSheet();
    } catch (error) {
      if (!mounted) return;

      _showMessage(_readableError(error), color: const Color(0xFFD32F2F));
    } finally {
      if (mounted) {
        setState(() {
          _isSendingSos = false;
        });
      }
    }
  }

  Future<void> _markSafe() async {
    final String alertId = _activeAlertId ?? '';

    try {
      if (alertId.isNotEmpty) {
        await _sosService.markSafe(alertId: alertId);
      }
    } catch (_) {}

    if (!mounted) return;

    setState(() {
      _emergencyActive = false;
      _isInsideSafeZone = true;
      _activeAlertId = null;
    });

    _addActivity(
      title: 'Marked safe',
      subtitle: 'Emergency mode has been turned off',
      icon: Icons.check_circle_rounded,
      color: const Color(0xFF2E7D32),
    );

    _showMessage('You are marked safe now.', color: const Color(0xFF2E7D32));
  }

  void _showSosActivatedSheet() {
    if (!mounted) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.black12,
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
                const SizedBox(height: 18),
                const CircleAvatar(
                  radius: 34,
                  backgroundColor: Color(0xFFFFEBEE),
                  child: Icon(
                    Icons.sos_rounded,
                    size: 34,
                    color: Color(0xFFD32F2F),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Emergency Activated',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  _guardians.isEmpty
                      ? 'Your SOS is active. Add guardians from People tab.'
                      : 'Your SOS is active. Live location sharing is enabled.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black54, fontSize: 14),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _callEmergency();
                        },
                        icon: const Icon(Icons.call_rounded),
                        label: const Text('Call Help'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          await _markSafe();
                        },
                        icon: const Icon(Icons.check_circle_rounded),
                        label: const Text('Mark Safe'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF2E7D32),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _callEmergency() {
    if (!mounted) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Emergency Contacts',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                EmergencyContactTile(
                  title: 'Police Helpline',
                  subtitle: '15',
                  icon: Icons.local_police_rounded,
                  color: const Color(0xFF1565C0),
                  onTap: () {
                    Navigator.pop(context);
                    _showMessage('Calling Police Helpline...');
                  },
                ),
                const SizedBox(height: 10),
                EmergencyContactTile(
                  title: 'Rescue 1122',
                  subtitle: '1122',
                  icon: Icons.medical_services_rounded,
                  color: const Color(0xFFD32F2F),
                  onTap: () {
                    Navigator.pop(context);
                    _showMessage('Calling Rescue 1122...');
                  },
                ),
                const SizedBox(height: 10),
                EmergencyContactTile(
                  title: 'No Guardian Added',
                  subtitle: 'Add guardian from People tab',
                  icon: Icons.person_add_alt_1_rounded,
                  color: const Color(0xFFEF6C00),
                  onTap: () {
                    Navigator.pop(context);
                    _goTo(3);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _applyTrackingResult(TrackingScreenResult result) {
    setState(() {
      _sharingLocation = result.sharingLocation;
      _currentLocation = result.location;
      _lastLocationUpdate = result.lastUpdated;
      _isInsideSafeZone = result.isInsideSafeZone;
    });
  }

  String _formatTime(DateTime time) {
    final int hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final String minute = time.minute.toString().padLeft(2, '0');
    final String suffix = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $suffix';
  }

  String _timeAgo(DateTime time) {
    final Duration diff = DateTime.now().difference(time);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} hr ago';

    return '${diff.inDays} day ago';
  }

  String _readableError(Object error) {
    final String raw = error.toString();

    if (raw.startsWith('Exception: ')) {
      return raw.replaceFirst('Exception: ', '');
    }

    return raw;
  }

  String _userEmail() {
    final String email = FirebaseAuth.instance.currentUser?.email?.trim() ?? '';
    return email.isNotEmpty ? email : 'victim@safetyapp.com';
  }

  String _userName() {
    final user = FirebaseAuth.instance.currentUser;

    final displayName = user?.displayName?.trim() ?? '';
    if (displayName.isNotEmpty) return displayName;

    final email = user?.email?.trim() ?? '';
    if (email.contains('@')) {
      return email.split('@').first;
    }

    return 'Victim';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: _VictimTopHeader(
                title: _titles[_currentIndex],
                subtitle: _userEmail(),
                icon: _headerIcons[_currentIndex],
                onLogout: () => _logout(context),
              ),
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const BouncingScrollPhysics(),
              onPageChanged: (index) {
                setState(() {
                  _currentIndex = index;
                });
              },
              children: [
                VictimHomeTab(
                  victimName: _userName(),
                  emergencyActive: _emergencyActive,
                  sharingLocation: _sharingLocation,
                  isInsideSafeZone: _isInsideSafeZone,
                  currentLocation: _currentLocation,
                  lastAlertTime: _lastAlertTime,
                  guardians: _guardians,
                  activities: _activities,
                  onSosTap: _handleSosTap,
                  onOpenTracking: () => _goTo(1),
                  onOpenRecording: () => _goTo(2),
                  onEmergencyCall: _callEmergency,
                  onOpenGuardians: () => _goTo(3),
                  onOpenActivity: () => _goTo(4),
                  onCallGuardian: (guardian) {
                    _showMessage('Calling ${guardian.name}...');
                  },
                  onMessageGuardian: (guardian) {
                    _showMessage('Messaging ${guardian.name}...');
                  },
                  formatTime: _formatTime,
                  timeAgo: _timeAgo,
                ),
                VictimTrackingTab(
                  initialLocation: _currentLocation,
                  initialSharingLocation: _sharingLocation,
                  initialLastUpdated: _lastLocationUpdate,
                  initialInsideSafeZone: _isInsideSafeZone,
                  onChanged: _applyTrackingResult,
                ),
                VictimRecordingTab(onActivityAdded: _addActivityModel),
                VictimGuardiansTab(
                  onCallGuardian: (guardian) {
                    _showMessage('Calling ${guardian.name}...');
                  },
                  onMessageGuardian: (guardian) {
                    _showMessage('Messaging ${guardian.name}...');
                  },
                ),
                VictimActivityTab(activities: _activities),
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
            currentIndex: _currentIndex,
            onSelect: _goTo,
          ),
        ),
      ),
    );
  }
}

class _VictimTopHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onLogout;

  const _VictimTopHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: Colors.white,
        border: Border.all(color: const Color(0xFFDDE4FF)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: const Color(0xFF3949AB),
            child: Icon(icon, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onLogout,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
    );
  }
}

class _PremiumPillBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;

  const _PremiumPillBottomNav({
    required this.currentIndex,
    required this.onSelect,
  });

  static const List<_NavItemData> _items = <_NavItemData>[
    _NavItemData(label: 'Home', icon: Icons.home_outlined),
    _NavItemData(label: 'Track', icon: Icons.location_on_outlined),
    _NavItemData(label: 'Record', icon: Icons.mic_none_rounded),
    _NavItemData(label: 'People', icon: Icons.people_outline_rounded),
    _NavItemData(label: 'Activity', icon: Icons.history_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 74,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFDDE4FF)),
      ),
      child: Row(
        children: List.generate(_items.length, (index) {
          final item = _items[index];
          final selected = index == currentIndex;

          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => onSelect(index),
              child: Container(
                decoration: BoxDecoration(
                  color: selected
                      ? const Color(0xFF3949AB)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.icon,
                      color: selected ? Colors.white : Colors.black54,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _NavItemData {
  final String label;
  final IconData icon;

  const _NavItemData({required this.label, required this.icon});
}
