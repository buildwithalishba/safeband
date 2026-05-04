import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../ui/guardian_ui.dart';

class GuardianAlertsTab extends StatefulWidget {
  const GuardianAlertsTab({super.key});

  @override
  State<GuardianAlertsTab> createState() => _GuardianAlertsTabState();
}

class _GuardianAlertsTabState extends State<GuardianAlertsTab> {
  static const String _prefsKey = 'guardian_alerts_setup_v1';
  static const String _policeNumber = '15';
  static const String _rescueNumber = '1122';

  bool _isLoading = true;
  String _victimNumber = '';
  List<_EmergencyContact> _contacts = const [];

  @override
  void initState() {
    super.initState();
    _loadSetup();
  }

  Future<void> _loadSetup() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);

    if (raw == null || raw.trim().isEmpty) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _victimNumber = '';
        _contacts = const [];
      });
      return;
    }

    try {
      final Map<String, dynamic> json = Map<String, dynamic>.from(
        jsonDecode(raw) as Map,
      );

      final victimNumber = (json['victimNumber'] as String?)?.trim() ?? '';
      final contactsJson = (json['contacts'] as List<dynamic>? ?? const []);

      final contacts = contactsJson
          .map(
            (item) => _EmergencyContact.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _victimNumber = victimNumber;
        _contacts = contacts;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _victimNumber = '';
        _contacts = const [];
      });
    }
  }

  Future<void> _persistSetup() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _prefsKey,
      jsonEncode({
        'victimNumber': _victimNumber.trim(),
        'contacts': _contacts.map((e) => e.toJson()).toList(),
      }),
    );
  }

  Future<void> _openSetupPage({
    bool focusContacts = false,
    bool openVictimEditorFirst = false,
  }) async {
    final result = await Navigator.of(context).push<_AlertsSetupResult>(
      MaterialPageRoute(
        builder: (_) => _GuardianAlertsSetupPage(
          initialVictimNumber: _victimNumber,
          initialContacts: _contacts,
          focusContacts: focusContacts,
          openVictimEditorFirst: openVictimEditorFirst,
        ),
      ),
    );

    if (result == null || !mounted) return;

    setState(() {
      _victimNumber = result.victimNumber.trim();
      _contacts = result.contacts;
    });

    await _persistSetup();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Emergency setup saved'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _resetSetup() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);

    if (!mounted) return;
    setState(() {
      _victimNumber = '';
      _contacts = const [];
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Emergency setup cleared'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleMenuAction(_AlertsMenuAction action) async {
    switch (action) {
      case _AlertsMenuAction.editVictimNumber:
        await _openSetupPage(openVictimEditorFirst: true);
        return;
      case _AlertsMenuAction.manageContacts:
        await _openSetupPage(focusContacts: true);
        return;
      case _AlertsMenuAction.addContact:
        await _openSetupPage(focusContacts: true);
        return;
      case _AlertsMenuAction.resetSetup:
        final shouldReset =
            await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Reset emergency setup?'),
                content: const Text(
                  'This will remove the saved victim number and all emergency contacts from this device.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Reset'),
                  ),
                ],
              ),
            ) ??
            false;

        if (shouldReset) {
          await _resetSetup();
        }
        return;
    }
  }

  Future<void> _makeCall(String number, {String? emptyMessage}) async {
    final trimmed = number.trim();

    if (trimmed.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(emptyMessage ?? 'This number is not set yet'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: trimmed);
    final launched = await launchUrl(uri);

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open the dialer for $trimmed'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).padding.bottom + 110;
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 14, 16, bottomPad),
      children: [
        NeonOutline(
          radius: BorderRadius.circular(28),
          stroke: 1,
          child: GlassCard(
            opacity: 0.95,
            borderRadius: BorderRadius.circular(28),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.fromARGB(255, 246, 76, 60),
                            Color.fromARGB(255, 220, 52, 52),
                          ],
                        ),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.22),
                          width: 1.2,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x22FF5252),
                            blurRadius: 18,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.health_and_safety_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Emergency Actions',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                          color: onSurface.withOpacity(0.94),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PopupMenuButton<_AlertsMenuAction>(
                      icon: Icon(
                        Icons.more_vert_rounded,
                        color: const Color.fromARGB(
                          255,
                          87,
                          32,
                          84,
                        ).withOpacity(0.92),
                      ),
                      onSelected: _handleMenuAction,
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                          value: _AlertsMenuAction.editVictimNumber,
                          child: Text('Set victim number'),
                        ),
                        PopupMenuItem(
                          value: _AlertsMenuAction.manageContacts,
                          child: Text('Manage contacts'),
                        ),
                        PopupMenuItem(
                          value: _AlertsMenuAction.addContact,
                          child: Text('Add contact'),
                        ),
                        PopupMenuDivider(),
                        PopupMenuItem(
                          value: _AlertsMenuAction.resetSetup,
                          child: Text('Reset setup'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 158,
                        child: _PrimaryActionButton(
                          title: 'Call Police',
                          icon: Icons.local_police_rounded,
                          colors: const [
                            Color.fromARGB(255, 246, 65, 52),
                            Color.fromARGB(255, 220, 13, 13),
                          ],
                          subtitle: 'Emergency line 15',
                          onTap: () => _makeCall(_policeNumber),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 158,
                        child: _PrimaryActionButton(
                          title: 'Call Victim',
                          subtitle: _victimNumber.isEmpty
                              ? 'Set number first'
                              : _victimNumber,
                          icon: Icons.call_rounded,
                          colors: const [
                            Color(0xFF2563EB),
                            Color.fromARGB(255, 12, 17, 142),
                          ],
                          onTap: () => _makeCall(
                            _victimNumber,
                            emptyMessage:
                                'Set the victim number from the menu first',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _SecondaryActionButton(
                  title: 'Call Rescue',
                  subtitle: 'Quick access to 1122',
                  icon: Icons.medical_services_outlined,
                  onTap: () => _makeCall(_rescueNumber),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _InfoPill(
                        icon: Icons.phone_android_rounded,
                        label: 'Victim',
                        value: _victimNumber.isEmpty
                            ? 'Not set yet'
                            : _victimNumber,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _InfoPill(
                        icon: Icons.groups_rounded,
                        label: 'Contacts',
                        value: '${_contacts.length} saved',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                'Emergency Contacts',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: onSurface.withOpacity(0.94),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => _openSetupPage(focusContacts: true),
              icon: const Icon(Icons.edit_rounded, size: 18),
              label: const Text('Edit'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_contacts.isEmpty)
          _EmptyContactsCard(
            onSetupTap: () => _openSetupPage(focusContacts: true),
          )
        else
          ..._contacts.map(
            (contact) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _EmergencyContactCard(
                contact: contact,
                onCall: () => _makeCall(contact.phoneNumber),
              ),
            ),
          ),
      ],
    );
  }
}

enum _AlertsMenuAction {
  editVictimNumber,
  manageContacts,
  addContact,
  resetSetup,
}

class _AlertsSetupResult {
  final String victimNumber;
  final List<_EmergencyContact> contacts;

  const _AlertsSetupResult({
    required this.victimNumber,
    required this.contacts,
  });
}

class _EmergencyContact {
  final String name;
  final String relation;
  final String phoneNumber;

  const _EmergencyContact({
    required this.name,
    required this.relation,
    required this.phoneNumber,
  });

  _EmergencyContact copyWith({
    String? name,
    String? relation,
    String? phoneNumber,
  }) {
    return _EmergencyContact(
      name: name ?? this.name,
      relation: relation ?? this.relation,
      phoneNumber: phoneNumber ?? this.phoneNumber,
    );
  }

  Map<String, dynamic> toJson() {
    return {'name': name, 'relation': relation, 'phoneNumber': phoneNumber};
  }

  factory _EmergencyContact.fromJson(Map<String, dynamic> json) {
    return _EmergencyContact(
      name: (json['name'] as String? ?? '').trim(),
      relation: (json['relation'] as String? ?? '').trim(),
      phoneNumber: (json['phoneNumber'] as String? ?? '').trim(),
    );
  }
}

class _GuardianAlertsSetupPage extends StatefulWidget {
  final String initialVictimNumber;
  final List<_EmergencyContact> initialContacts;
  final bool focusContacts;
  final bool openVictimEditorFirst;

  const _GuardianAlertsSetupPage({
    required this.initialVictimNumber,
    required this.initialContacts,
    required this.focusContacts,
    required this.openVictimEditorFirst,
  });

  @override
  State<_GuardianAlertsSetupPage> createState() =>
      _GuardianAlertsSetupPageState();
}

class _GuardianAlertsSetupPageState extends State<_GuardianAlertsSetupPage> {
  late final TextEditingController _victimController;
  late List<_EmergencyContact> _draftContacts;
  final GlobalKey _contactsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _victimController = TextEditingController(text: widget.initialVictimNumber);
    _draftContacts = List<_EmergencyContact>.from(widget.initialContacts);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      if (widget.openVictimEditorFirst) {
        await _editVictimNumber();
      } else if (widget.focusContacts) {
        final ctx = _contactsKey.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _victimController.dispose();
    super.dispose();
  }

  Future<void> _editVictimNumber() async {
    FocusScope.of(context).unfocus();

    final saved = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _BottomSheetShell(
          title: 'Set victim number',
          child: _PhoneEditorSheet(
            initialValue: _victimController.text,
            hintText: 'Enter victim phone number',
            buttonText: 'Save number',
          ),
        );
      },
    );

    if (!mounted || saved == null) return;

    setState(() {
      _victimController.text = saved.trim();
    });
  }

  Future<void> _addContact() async {
    final result = await showModalBottomSheet<_EmergencyContact>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return const _BottomSheetShell(
          title: 'Add emergency contact',
          child: _ContactEditorSheet(),
        );
      },
    );

    if (result == null) return;

    setState(() {
      _draftContacts = [..._draftContacts, result];
    });
  }

  Future<void> _editContact(int index) async {
    final result = await showModalBottomSheet<_EmergencyContact>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _BottomSheetShell(
          title: 'Edit emergency contact',
          child: _ContactEditorSheet(contact: _draftContacts[index]),
        );
      },
    );

    if (result == null) return;

    setState(() {
      final updated = [..._draftContacts];
      updated[index] = result;
      _draftContacts = updated;
    });
  }

  void _deleteContact(int index) {
    final updated = [..._draftContacts]..removeAt(index);
    setState(() {
      _draftContacts = updated;
    });
  }

  void _saveAndClose() {
    FocusScope.of(context).unfocus();

    final result = _AlertsSetupResult(
      victimNumber: _victimController.text.trim(),
      contacts: _draftContacts,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pop(result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    return SafeBandBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: NeonOutline(
                  radius: BorderRadius.circular(24),
                  stroke: 1,
                  child: GlassCard(
                    opacity: 0.94,
                    borderRadius: BorderRadius.circular(24),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: kPrimaryNavy.withOpacity(0.92),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Emergency Setup',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: onSurface.withOpacity(0.94),
                            ),
                          ),
                        ),
                        FilledButton(
                          onPressed: _saveAndClose,
                          style: FilledButton.styleFrom(
                            backgroundColor: kPrimaryNavy,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text('Save'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(16, 6, 16, bottomInset + 24),
                  children: [
                    NeonOutline(
                      radius: BorderRadius.circular(28),
                      stroke: 1,
                      child: GlassCard(
                        opacity: 0.95,
                        borderRadius: BorderRadius.circular(28),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(18),
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        kPrimaryNavy,
                                        kIndigo.withOpacity(0.95),
                                      ],
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.settings_phone_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Setup Center',
                                        style: theme.textTheme.titleLarge
                                            ?.copyWith(
                                              fontWeight: FontWeight.w900,
                                              color: onSurface.withOpacity(
                                                0.94,
                                              ),
                                            ),
                                      ),

                                      // const SizedBox(height: 4),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _InfoPill(
                                    icon: Icons.phone_android_rounded,
                                    label: 'Victim',
                                    value: _victimController.text.trim().isEmpty
                                        ? 'Not set'
                                        : _victimController.text.trim(),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _InfoPill(
                                    icon: Icons.groups_rounded,
                                    label: 'Contacts',
                                    value: '${_draftContacts.length} saved',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    NeonOutline(
                      radius: BorderRadius.circular(24),
                      stroke: 1,
                      child: GlassCard(
                        opacity: 0.94,
                        borderRadius: BorderRadius.circular(24),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Victim Number',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: onSurface.withOpacity(0.94),
                              ),
                            ),

                            // const SizedBox(height: 6),
                            const SizedBox(height: 14),
                            _FieldPreview(
                              icon: Icons.phone_in_talk_rounded,
                              value: _victimController.text.trim().isEmpty
                                  ? 'No victim number saved yet'
                                  : _victimController.text.trim(),
                              actionLabel: 'Edit',
                              onTap: _editVictimNumber,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    NeonOutline(
                      key: _contactsKey,
                      radius: BorderRadius.circular(24),
                      stroke: 1,
                      child: GlassCard(
                        opacity: 0.94,
                        borderRadius: BorderRadius.circular(24),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Emergency Contacts',
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w900,
                                          color: onSurface.withOpacity(0.94),
                                        ),
                                  ),
                                ),
                                FilledButton.icon(
                                  onPressed: _addContact,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: kPrimaryNavy,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  icon: const Icon(Icons.add_rounded, size: 18),
                                  label: const Text('Add'),
                                ),
                              ],
                            ),

                            // const SizedBox(height: 6),
                            const SizedBox(height: 14),
                            if (_draftContacts.isEmpty)
                              _SetupEmptyCard(onTap: _addContact)
                            else
                              ...List.generate(_draftContacts.length, (index) {
                                final contact = _draftContacts[index];

                                return Padding(
                                  padding: EdgeInsets.only(
                                    bottom: index == _draftContacts.length - 1
                                        ? 0
                                        : 12,
                                  ),
                                  child: _EditableContactCard(
                                    contact: contact,
                                    onEdit: () => _editContact(index),
                                    onDelete: () => _deleteContact(index),
                                  ),
                                );
                              }),
                          ],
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
    );
  }
}

class _BottomSheetShell extends StatelessWidget {
  final String title;
  final Widget child;

  const _BottomSheetShell({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        0,
        12,
        MediaQuery.of(context).viewInsets.bottom + 12,
      ),
      child: NeonOutline(
        radius: BorderRadius.circular(28),
        stroke: 1,
        child: GlassCard(
          opacity: 0.98,
          borderRadius: BorderRadius.circular(28),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 14),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhoneEditorSheet extends StatefulWidget {
  final String initialValue;
  final String hintText;
  final String buttonText;

  const _PhoneEditorSheet({
    required this.initialValue,
    required this.hintText,
    required this.buttonText,
  });

  @override
  State<_PhoneEditorSheet> createState() => _PhoneEditorSheetState();
}

class _PhoneEditorSheetState extends State<_PhoneEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _controller,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Phone number',
              hintText: widget.hintText,
              prefixIcon: const Icon(Icons.phone_rounded),
            ),
            validator: (value) {
              final text = (value ?? '').trim();
              if (text.isEmpty) {
                return 'Please enter a phone number';
              }
              if (text.length < 3) {
                return 'This number looks too short';
              }
              return null;
            },
            onFieldSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: kPrimaryNavy,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(widget.buttonText),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactEditorSheet extends StatefulWidget {
  final _EmergencyContact? contact;

  const _ContactEditorSheet({this.contact});

  @override
  State<_ContactEditorSheet> createState() => _ContactEditorSheetState();
}

class _ContactEditorSheetState extends State<_ContactEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _relationController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.contact?.name ?? '');
    _relationController = TextEditingController(
      text: widget.contact?.relation ?? '',
    );
    _phoneController = TextEditingController(
      text: widget.contact?.phoneNumber ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _relationController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.pop(
      context,
      _EmergencyContact(
        name: _nameController.text.trim(),
        relation: _relationController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.contact != null;

    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _nameController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Contact name',
              hintText: 'Enter full name',
              prefixIcon: Icon(Icons.person_rounded),
            ),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) {
                return 'Please enter a contact name';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _relationController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Relation',
              hintText: 'Mother, Brother, Friend...',
              prefixIcon: Icon(Icons.badge_rounded),
            ),
            validator: (value) {
              if ((value ?? '').trim().isEmpty) {
                return 'Please enter the relation';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              labelText: 'Phone number',
              hintText: 'Enter phone number',
              prefixIcon: Icon(Icons.phone_rounded),
            ),
            validator: (value) {
              final text = (value ?? '').trim();
              if (text.isEmpty) {
                return 'Please enter a phone number';
              }
              if (text.length < 3) {
                return 'This number looks too short';
              }
              return null;
            },
            onFieldSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: kPrimaryNavy,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(editing ? 'Save changes' : 'Add contact'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;

  const _PrimaryActionButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Ink(
          height: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
            border: Border.all(color: Colors.white.withOpacity(0.18), width: 1),
            boxShadow: [
              BoxShadow(
                color: colors.last.withOpacity(0.22),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                top: -12,
                right: -12,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.10),
                  ),
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withOpacity(0.18)),
                    ),
                    child: Icon(icon, color: Colors.white, size: 30),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white.withOpacity(0.90),
                      height: 1.3,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecondaryActionButton extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _SecondaryActionButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withOpacity(0.96),
                const Color(0xFFF6F9FF).withOpacity(0.96),
              ],
            ),
            border: Border.all(color: kPrimaryNavy.withOpacity(0.08)),
            boxShadow: [
              BoxShadow(
                color: kPrimaryNavy.withOpacity(0.06),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFE8F1FF), Color(0xFFDCE8FF)],
                  ),
                ),
                child: Icon(icon, color: kPrimaryNavy),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: onSurface.withOpacity(0.92),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: onSurface.withOpacity(0.66),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAFBF1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.call_rounded, color: Color(0xFF1FA463)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoPill({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: onSurface.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: onSurface.withOpacity(0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: kPrimaryNavy),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: onSurface.withOpacity(0.56),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: onSurface.withOpacity(0.88),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmergencyContactCard extends StatelessWidget {
  final _EmergencyContact contact;
  final VoidCallback onCall;

  const _EmergencyContactCard({required this.contact, required this.onCall});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    final initial = contact.name.trim().isEmpty
        ? '?'
        : contact.name.trim().substring(0, 1).toUpperCase();

    return NeonOutline(
      radius: BorderRadius.circular(24),
      stroke: 1,
      child: GlassCard(
        opacity: 0.94,
        borderRadius: BorderRadius.circular(24),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    kPrimaryNavy.withOpacity(0.95),
                    kIndigo.withOpacity(0.90),
                  ],
                ),
              ),
              child: Text(
                initial,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    contact.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: onSurface.withOpacity(0.94),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    contact.relation,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: onSurface.withOpacity(0.62),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    contact.phoneNumber,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: onSurface.withOpacity(0.82),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: onCall,
                child: Ink(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: kIndigo.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: kIndigo.withOpacity(0.18)),
                  ),
                  child: Icon(
                    Icons.call_rounded,
                    color: kPrimaryNavy,
                    size: 22,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditableContactCard extends StatelessWidget {
  final _EmergencyContact contact;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _EditableContactCard({
    required this.contact,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final initial = contact.name.trim().isEmpty
        ? '?'
        : contact.name.trim().substring(0, 1).toUpperCase();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: onSurface.withOpacity(0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: onSurface.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  kPrimaryNavy.withOpacity(0.95),
                  kIndigo.withOpacity(0.90),
                ],
              ),
            ),
            child: Text(
              initial,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  contact.name,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 3),
                Text(
                  '${contact.relation} • ${contact.phoneNumber}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: onSurface.withOpacity(0.66),
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Edit',
            onPressed: onEdit,
            icon: const Icon(Icons.edit_rounded),
          ),
          IconButton(
            tooltip: 'Delete',
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
    );
  }
}

class _FieldPreview extends StatelessWidget {
  final IconData icon;
  final String value;
  final String actionLabel;
  final VoidCallback onTap;

  const _FieldPreview({
    required this.icon,
    required this.value,
    required this.actionLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: onSurface.withOpacity(0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: onSurface.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          Icon(icon, color: kPrimaryNavy),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: onSurface.withOpacity(0.88),
              ),
            ),
          ),
          TextButton(onPressed: onTap, child: Text(actionLabel)),
        ],
      ),
    );
  }
}

class _EmptyContactsCard extends StatelessWidget {
  final VoidCallback onSetupTap;

  const _EmptyContactsCard({required this.onSetupTap});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return NeonOutline(
      radius: BorderRadius.circular(24),
      stroke: 1,
      child: GlassCard(
        opacity: 0.94,
        borderRadius: BorderRadius.circular(24),
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                color: kIndigo.withOpacity(0.10),
              ),
              child: Icon(
                Icons.group_add_rounded,
                color: kPrimaryNavy,
                size: 32,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No emergency contacts yet',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
                color: onSurface.withOpacity(0.92),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Add trusted contacts from the menu to make this tab more useful.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: onSurface.withOpacity(0.66),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onSetupTap,
              style: FilledButton.styleFrom(
                backgroundColor: kPrimaryNavy,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              icon: const Icon(Icons.tune_rounded, size: 18),
              label: const Text('Open setup'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SetupEmptyCard extends StatelessWidget {
  final VoidCallback onTap;

  const _SetupEmptyCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: onSurface.withOpacity(0.04),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: onSurface.withOpacity(0.08)),
      ),
      child: Column(
        children: [
          Icon(Icons.group_add_rounded, color: kPrimaryNavy, size: 32),
          const SizedBox(height: 10),
          Text(
            'No contacts added yet',
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            'Tap below to add your first trusted contact.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: onSurface.withOpacity(0.64),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onTap,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add contact'),
          ),
        ],
      ),
    );
  }
}

class _SimpleBullet extends StatelessWidget {
  final String text;

  const _SimpleBullet({required this.text});

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: kPrimaryNavy,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: onSurface.withOpacity(0.74),
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [Icon(icon, size: 20), const SizedBox(width: 10), Text(label)],
    );
  }
}
