import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'victim_models.dart';

class VictimGuardiansTab extends StatefulWidget {
  final void Function(GuardianModel guardian) onCallGuardian;
  final void Function(GuardianModel guardian) onMessageGuardian;

  const VictimGuardiansTab({
    super.key,
    required this.onCallGuardian,
    required this.onMessageGuardian,
  });

  @override
  State<VictimGuardiansTab> createState() => _VictimGuardiansTabState();
}

class _VictimGuardiansTabState extends State<VictimGuardiansTab> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseDatabase _database = FirebaseDatabase.instance;

  late final DatabaseReference _guardiansRef;

  @override
  void initState() {
    super.initState();

    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      throw Exception('User not logged in');
    }

    _guardiansRef = _database.ref('victims/$uid/guardians');
  }

  Future<void> _addGuardian({
    required String name,
    required String relation,
    required String phone,
  }) async {
    final newGuardianRef = _guardiansRef.push();

    await newGuardianRef.set({
      'name': name.trim(),
      'relation': relation.trim(),
      'phone': phone.trim(),
      'createdAt': ServerValue.timestamp,
    });
  }

  Future<void> _deleteGuardian(String guardianId) async {
    await _guardiansRef.child(guardianId).remove();
  }

  void _showAddGuardianDialog() {
    final nameController = TextEditingController();
    final relationController = TextEditingController();
    final phoneController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Add Guardian'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Guardian Name',
                      prefixIcon: Icon(Icons.person),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Name required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: relationController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Relation',
                      prefixIcon: Icon(Icons.family_restroom),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Relation required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      prefixIcon: Icon(Icons.phone),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Phone required';
                      }

                      if (value.trim().length < 10) {
                        return 'Enter valid phone number';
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
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;

                await _addGuardian(
                  name: nameController.text,
                  relation: relationController.text,
                  phone: phoneController.text,
                );

                if (context.mounted) {
                  Navigator.pop(context);
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmDelete(GuardianModel guardian) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete Guardian'),
          content: Text('Do you want to delete ${guardian.name}?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete == true) {
      await _deleteGuardian(guardian.id);
    }
  }

  List<GuardianModel> _parseGuardians(DatabaseEvent event) {
    final data = event.snapshot.value;

    if (data == null) return [];

    final Map<dynamic, dynamic> guardiansMap = data as Map<dynamic, dynamic>;

    return guardiansMap.entries.map((entry) {
      return GuardianModel.fromMap(
        entry.key.toString(),
        entry.value as Map<dynamic, dynamic>,
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7FB),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddGuardianDialog,
        backgroundColor: const Color(0xFF3949AB),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Add Guardian',
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: StreamBuilder<DatabaseEvent>(
        stream: _guardiansRef.onValue,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Something went wrong'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final guardians = _parseGuardians(snapshot.data!);

          if (guardians.isEmpty) {
            return const Center(
              child: Text(
                'No guardian added yet',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.black54,
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: guardians.length,
            itemBuilder: (context, index) {
              final GuardianModel guardian = guardians[index];

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: const Color(
                          0xFF3949AB,
                        ).withOpacity(0.12),
                        child: Text(
                          guardian.name.isNotEmpty
                              ? guardian.name.substring(0, 1).toUpperCase()
                              : '?',
                          style: const TextStyle(
                            color: Color(0xFF3949AB),
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              guardian.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              guardian.relation,
                              style: const TextStyle(
                                color: Colors.black54,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              guardian.phone,
                              style: const TextStyle(
                                color: Colors.black54,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => widget.onMessageGuardian(guardian),
                        icon: const Icon(Icons.message_rounded),
                      ),
                      IconButton(
                        onPressed: () => widget.onCallGuardian(guardian),
                        icon: const Icon(Icons.call_rounded),
                      ),
                      IconButton(
                        onPressed: () => _confirmDelete(guardian),
                        icon: const Icon(
                          Icons.delete_rounded,
                          color: Colors.red,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
