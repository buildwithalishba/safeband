import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'clean_text_field.dart';
import 'role_card.dart';
import 'guardian_dashboard.dart';
import 'victim_dashboard.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;

  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();
  final safeBandCtrl = TextEditingController(); // SafeBand Number Controller

  String selectedRole = 'guardian'; // default
  String errorText = '';
  bool hidePassword = true;
  bool hideConfirm = true;
  bool loading = false;

  @override
  void dispose() {
    emailCtrl.dispose();
    passCtrl.dispose();
    confirmCtrl.dispose();
    safeBandCtrl.dispose();
    super.dispose();
  }

  void _clearFieldsAfterSignup() {
    emailCtrl.clear();
    passCtrl.clear();
    confirmCtrl.clear();
    safeBandCtrl.clear(); // Clear SafeBand number
    selectedRole = 'guardian';
    hidePassword = true;
    hideConfirm = true;
    errorText = '';
  }

  void _setError(String msg) {
    if (!mounted) return;
    setState(() => errorText = msg);
  }

  Future<void> _navigateByRole(String role) async {
    if (!mounted) return;
    final r = role.toLowerCase().trim();
    if (r == 'guardian') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const GuardianDashboard()),
      );
    } else if (r == 'victim') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const VictimDashboard()),
      );
    } else {
      _setError('Invalid role found. Please contact support.');
    }
  }

  // LOGIN: email/password -> read role -> go dashboard OR show error
  Future<void> _login() async {
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text;

    try {
      setState(() {
        loading = true;
        errorText = '';
      });

      final cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: pass,
      );

      final uid = cred.user?.uid;
      if (uid == null) {
        _setError('Login failed. Please try again.');
        return;
      }

      final ref = FirebaseDatabase.instance.ref().child('users').child(uid);
      final snapshot = await ref.get();

      final data = snapshot.value;
      if (data is! Map) {
        await FirebaseAuth.instance.signOut();
        _setError('Does not Matched! Role is missing.');
        return;
      }

      final savedEmail = (data['email'] ?? '').toString().trim().toLowerCase();
      final role = (data['role'] ?? '').toString().trim().toLowerCase();

      // ✅ Email match check (as you requested)
      if (savedEmail != email.toLowerCase()) {
        await FirebaseAuth.instance.signOut();
        _setError('Email and Password does not Matched.');
        return;
      }

      if (role.isEmpty) {
        await FirebaseAuth.instance.signOut();
        _setError('Does not Matched! Role is missing');
        return;
      }

      await _navigateByRole(role);
    } on FirebaseAuthException catch (e) {
      _setError(e.message ?? 'Login failed');
    } catch (e) {
      _setError('Login error: $e');
    } finally {
      if (!mounted) return;
      setState(() => loading = false);
    }
  }

  // SIGNUP: create auth -> save role/email -> go dashboard by role
  Future<void> _signup() async {
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text;
    final safeBandNumber = safeBandCtrl.text.trim(); // SafeBand number

    try {
      setState(() {
        loading = true;
        errorText = '';
      });

      final userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: pass);

      final uid = userCredential.user?.uid;
      if (uid == null) {
        _setError('Sign-up failed. Please try again.');
        return;
      }

      final role = selectedRole.toLowerCase().trim();
      await _saveRoleToRealtimeDatabase(uid, role, email, safeBandNumber);

      // Clear fields after successful signup
      _clearFieldsAfterSignup();

      // Navigate by role
      await _navigateByRole(role);
    } on FirebaseAuthException catch (e) {
      _setError(e.message ?? 'Sign-up failed');
    } catch (e) {
      _setError('Sign-up error: $e');
    } finally {
      if (!mounted) return;
      setState(() => loading = false);
    }
  }

  Future<void> _saveRoleToRealtimeDatabase(
    String userId,
    String role,
    String email,
    String safeBandNumber,
  ) async {
    final userRef = FirebaseDatabase.instance
        .ref()
        .child('users')
        .child(userId);
    await userRef.set({
      'email': email.trim(),
      'role': role, // 'guardian' or 'victim'
      'safeBandNumber': safeBandNumber, // Save SafeBand number
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  void _submit() {
    setState(() => errorText = '');

    final email = emailCtrl.text.trim();
    final pass = passCtrl.text;

    if (email.isEmpty || !email.contains('@')) {
      _setError('Please enter a valid email.');
      return;
    }
    if (pass.length < 6) {
      _setError('Password must be at least 6 characters.');
      return;
    }

    if (isLogin) {
      _login(); // ✅ now implemented
    } else {
      if (confirmCtrl.text != pass) {
        _setError('Passwords do not match.');
        return;
      }
      _signup();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = isLogin ? 'Welcome Back' : 'Create Account';
    final subTitle = isLogin ? 'Login to continue' : 'Sign up to get started';
    final buttonText = isLogin ? 'Login' : 'Sign Up';

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.fromARGB(255, 230, 236, 241), Color(0xFFEAF4FF)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),

              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isLogin ? 'Login' : 'Sign Up',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF0B1B3A),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Card container for input fields
                  Container(
                    constraints: const BoxConstraints(maxWidth: 460),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0B1B3A).withOpacity(0.08),
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ],
                      border: Border.all(color: const Color(0xFFE6EEF8)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0B1B3A),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subTitle,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF5C6C86),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Email
                        CleanTextField(
                          controller: emailCtrl,
                          label: 'Email',
                          hint: 'example@email.com',
                          prefix: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          obscureText: false,
                          suffix: null,
                        ),
                        const SizedBox(height: 12),

                        // Password
                        CleanTextField(
                          controller: passCtrl,
                          label: 'Password',
                          hint: 'Minimum 6 characters',
                          prefix: Icons.lock_outline,
                          keyboardType: TextInputType.text,
                          obscureText: hidePassword,
                          suffix: IconButton(
                            onPressed: () =>
                                setState(() => hidePassword = !hidePassword),
                            icon: Icon(
                              hidePassword
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              color: const Color(0xFF5C6C86),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // Confirm + Role only on Sign Up
                        if (!isLogin) ...[
                          CleanTextField(
                            controller: confirmCtrl,
                            label: 'Confirm Password',
                            hint: 'Re-enter password',
                            prefix: Icons.lock_reset_outlined,
                            keyboardType: TextInputType.text,
                            obscureText: hideConfirm,
                            suffix: IconButton(
                              onPressed: () =>
                                  setState(() => hideConfirm = !hideConfirm),
                              icon: Icon(
                                hideConfirm
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                                color: const Color(0xFF5C6C86),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Select Role',
                            style: TextStyle(
                              color: Color(0xFF0B1B3A),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: RoleCard(
                                  title: 'Guardian',
                                  subtitle: 'Monitor & receive alerts',
                                  icon: Icons.shield_outlined,
                                  selected: selectedRole == 'guardian',
                                  onTap: () =>
                                      setState(() => selectedRole = 'guardian'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: RoleCard(
                                  title: 'Victim',
                                  subtitle: 'Share location & SOS',
                                  icon: Icons.person_outline,
                                  selected: selectedRole == 'victim',
                                  onTap: () =>
                                      setState(() => selectedRole = 'victim'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // SafeBand Number Input Field
                          CleanTextField(
                            controller: safeBandCtrl,
                            label: 'SafeBand Number',
                            hint: 'Enter SafeBand number',
                            prefix: Icons.phone_android_rounded,
                            keyboardType: TextInputType.phone,
                            obscureText: false,
                            suffix: null,
                          ),
                          const SizedBox(height: 12),
                        ],

                        if (errorText.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFE6E6),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFFFB4B4),
                              ),
                            ),
                            child: Text(
                              errorText,
                              style: const TextStyle(
                                color: Color(0xFFB00020),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 18),

                        // Button
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF0B1B3A),
                              foregroundColor: Colors.white,
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: loading ? null : _submit,
                            child: loading
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.4,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(buttonText),
                          ),
                        ),

                        const SizedBox(height: 10),

                        Center(
                          child: TextButton(
                            onPressed: loading
                                ? null
                                : () => setState(() {
                                    isLogin = !isLogin;
                                    errorText = '';
                                    emailCtrl.clear();
                                    passCtrl.clear();
                                    confirmCtrl.clear();
                                    selectedRole = 'guardian';
                                    hidePassword = true;
                                    hideConfirm = true;
                                  }),
                            child: Text(
                              isLogin
                                  ? "Don't have an account? Sign Up"
                                  : 'Already have an account? Login',
                              style: const TextStyle(
                                color: Color(0xFF0B1B3A),
                                fontWeight: FontWeight.w700,
                              ),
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
        ),
      ),
    );
  }
}
