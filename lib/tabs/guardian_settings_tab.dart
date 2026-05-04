// ==========================
// lib/guardian/tabs/guardian_settings_tab.dart
// ==========================
import 'package:flutter/material.dart';
import '../../ui/guardian_ui.dart';

class GuardianSettingsTab extends StatelessWidget {
  const GuardianSettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom + 110;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 14, 16, bottomPad),
      children: const [
        SectionTitle(
          "Settings",
          subtitle: "Filhal empty — toggles & preferences baad mein yahan.",
        ),
        SizedBox(height: 14),
        EmptyTabCard(
          icon: Icons.settings_outlined,
          title: "Settings (Empty)",
          message: "Next: notifications + safe-zone + privacy.",
        ),
      ],
    );
  }
}
