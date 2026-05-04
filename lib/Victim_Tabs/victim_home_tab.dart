import 'package:flutter/material.dart';

import 'victim_models.dart';
import 'victim_widgets.dart';

class VictimHomeTab extends StatelessWidget {
  final String victimName;
  final bool emergencyActive;
  final bool sharingLocation;
  final bool isInsideSafeZone;
  final String currentLocation;
  final DateTime? lastAlertTime;
  final List<GuardianModel> guardians;
  final List<ActivityModel> activities;

  final VoidCallback onSosTap;
  final VoidCallback onOpenTracking;
  final VoidCallback onOpenRecording;
  final VoidCallback onEmergencyCall;
  final VoidCallback onOpenGuardians;
  final VoidCallback onOpenActivity;
  final void Function(GuardianModel guardian) onCallGuardian;
  final void Function(GuardianModel guardian) onMessageGuardian;
  final String Function(DateTime time) formatTime;
  final String Function(DateTime time) timeAgo;

  const VictimHomeTab({
    super.key,
    required this.victimName,
    required this.emergencyActive,
    required this.sharingLocation,
    required this.isInsideSafeZone,
    required this.currentLocation,
    required this.lastAlertTime,
    required this.guardians,
    required this.activities,
    required this.onSosTap,
    required this.onOpenTracking,
    required this.onOpenRecording,
    required this.onEmergencyCall,
    required this.onOpenGuardians,
    required this.onOpenActivity,
    required this.onCallGuardian,
    required this.onMessageGuardian,
    required this.formatTime,
    required this.timeAgo,
  });

  @override
  Widget build(BuildContext context) {
    final List<DashboardActionModel> quickActions = <DashboardActionModel>[
      DashboardActionModel(
        title: 'Live Tracking',
        subtitle: 'Open map details',
        icon: Icons.map_rounded,
        color: const Color(0xFF00897B),
        onTap: onOpenTracking,
      ),
      DashboardActionModel(
        title: 'Voice Recorder',
        subtitle: 'Capture audio proof',
        icon: Icons.mic_rounded,
        color: const Color(0xFFD32F2F),
        onTap: onOpenRecording,
      ),
      DashboardActionModel(
        title: 'Emergency Call',
        subtitle: 'Police or rescue',
        icon: Icons.call_rounded,
        color: const Color(0xFF1565C0),
        onTap: onEmergencyCall,
      ),
      DashboardActionModel(
        title: 'Guardians',
        subtitle: 'View all contacts',
        icon: Icons.people_alt_rounded,
        color: const Color(0xFF3949AB),
        onTap: onOpenGuardians,
      ),
      DashboardActionModel(
        title: 'Activity',
        subtitle: 'Open activity tab',
        icon: Icons.history_rounded,
        color: const Color(0xFFEF6C00),
        onTap: onOpenActivity,
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          VictimHeroCard(
            name: victimName,
            location: currentLocation,
            status: emergencyActive ? 'Emergency Active' : 'You Are Safe',
            isEmergency: emergencyActive,
            isSharingLocation: sharingLocation,
          ),
          const SizedBox(height: 16),
          DashboardStatusRow(
            isEmergency: emergencyActive,
            sharingLocation: sharingLocation,
            isInsideSafeZone: isInsideSafeZone,
            lastAlert: lastAlertTime == null
                ? 'No alert'
                : formatTime(lastAlertTime!),
          ),
          const SizedBox(height: 24),
          Center(
            child: SosActionCard(active: emergencyActive, onTap: onSosTap),
          ),
          const SizedBox(height: 24),
          const SectionHeader(title: 'Primary Controls'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FeatureCard(
                  title: 'Live Tracking',
                  subtitle: sharingLocation
                      ? 'Guardians can follow you'
                      : 'Location sharing is off',
                  icon: Icons.my_location_rounded,
                  color: const Color(0xFF00897B),
                  buttonLabel: 'Open Map',
                  onTap: onOpenTracking,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FeatureCard(
                  title: 'Voice Recorder',
                  subtitle: 'Record nearby audio quickly',
                  icon: Icons.mic_rounded,
                  color: const Color(0xFFD32F2F),
                  buttonLabel: 'Start',
                  onTap: onOpenRecording,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const SectionHeader(title: 'Quick Actions'),
          const SizedBox(height: 12),
          GridView.builder(
            itemCount: quickActions.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.08,
            ),
            itemBuilder: (context, index) {
              return DashboardActionCard(action: quickActions[index]);
            },
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
