import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import 'guardian_dashboard.dart';
import 'victim_dashboard.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const Color _bgTop = Color(0xFFF1F7FF);
  static const Color _bgBottom = Color(0xFFE7F2FF);

  static const Color _primary = Color.fromARGB(255, 12, 53, 130);
  static const Color _secondary = Color.fromARGB(255, 9, 130, 174);

  static const Color _accent = Color(0xFFE3A6C8);

  static const Color _textDark = Color(0xFF10264A);
  static const Color _textMuted = Color(0xFF6C7D98);
  static const Color _border = Color(0xFFD8E4F2);

  static const Color _error = Color(0xFFB42318);

  bool isLogin = true;

  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final confirmCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();

  String selectedRole = 'guardian';
  String errorText = '';
  bool hidePassword = true;
  bool hideConfirm = true;
  bool loading = false;

  @override
  void dispose() {
    emailCtrl.dispose();
    passCtrl.dispose();
    confirmCtrl.dispose();
    phoneCtrl.dispose();
    super.dispose();
  }

  void _clearFieldsAfterSignup() {
    emailCtrl.clear();
    passCtrl.clear();
    confirmCtrl.clear();
    phoneCtrl.clear();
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

  Future<void> _signup() async {
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text;
    final phoneNumber = phoneCtrl.text.trim();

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
      await _saveRoleToRealtimeDatabase(uid, role, email, phoneNumber);

      _clearFieldsAfterSignup();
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
    String phoneNumber,
  ) async {
    final phoneKey = phoneNumber.replaceAll(RegExp(r'[^0-9]'), '');

    await FirebaseDatabase.instance.ref('users/$userId').set({
      'email': email.trim(),
      'role': role,
      'phone': phoneNumber,
      'phoneKey': phoneKey,
      'createdAt': ServerValue.timestamp,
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
      _login();
    } else {
      if (confirmCtrl.text != pass) {
        _setError('Passwords do not match.');
        return;
      }
      _signup();
    }
    if (!isLogin) {
      final phone = phoneCtrl.text.trim();
      final phoneKey = phone.replaceAll(RegExp(r'[^0-9]'), '');

      if (phoneKey.length < 10) {
        _setError('Please enter a valid phone number.');
        return;
      }

      if (confirmCtrl.text != pass) {
        _setError('Passwords do not match.');
        return;
      }

      _signup();
    }
  }

  void _toggleMode() {
    setState(() {
      isLogin = !isLogin;
      errorText = '';
      emailCtrl.clear();
      passCtrl.clear();
      confirmCtrl.clear();
      selectedRole = 'guardian';
      hidePassword = true;
      hideConfirm = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = isLogin ? 'Welcome back' : 'Create\naccount';
    final buttonText = isLogin ? 'Login' : 'Sign Up';
    final IconData headerIcon = isLogin
        ? Icons.lock_rounded
        : Icons.person_add_alt_1_rounded;

    return Theme(
      data: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _primary,
          brightness: Brightness.light,
        ),
      ),
      child: Scaffold(
        body: Stack(
          children: [
            const _BackgroundLayer(),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 470),
                    child: Column(
                      children: [
                        _TopArtwork(isLogin: isLogin),
                        const SizedBox(height: 18),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(34),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(
                                22,
                                24,
                                22,
                                22,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(34),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Colors.white.withOpacity(0.78),
                                    Colors.white.withOpacity(0.94),
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.85),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: _primary.withOpacity(0.10),
                                    blurRadius: 40,
                                    offset: const Offset(0, 24),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          title,
                                          style: const TextStyle(
                                            fontSize: 31,
                                            height: 1.1,
                                            fontWeight: FontWeight.w900,
                                            color: _textDark,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 250,
                                        ),
                                        height: 78,
                                        width: 78,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            26,
                                          ),
                                          gradient: const LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [_primary, _secondary],
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: _primary.withOpacity(0.26),
                                              blurRadius: 24,
                                              offset: const Offset(0, 12),
                                            ),
                                          ],
                                        ),
                                        child: Center(
                                          child: AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 250,
                                            ),
                                            transitionBuilder:
                                                (child, animation) {
                                                  return ScaleTransition(
                                                    scale: animation,
                                                    child: FadeTransition(
                                                      opacity: animation,
                                                      child: child,
                                                    ),
                                                  );
                                                },
                                            child: Icon(
                                              headerIcon,
                                              key: ValueKey(headerIcon),
                                              color: Colors.white,
                                              size: 40,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 22),
                                  _ModeSwitcher(
                                    isLogin: isLogin,
                                    onChanged: (loginMode) {
                                      if (loading) return;
                                      if (loginMode != isLogin) {
                                        _toggleMode();
                                      }
                                    },
                                  ),
                                  const SizedBox(height: 22),
                                  _PremiumTextField(
                                    controller: emailCtrl,
                                    label: 'Email',
                                    hint: 'example@email.com',
                                    prefix: Icons.email_rounded,
                                    keyboardType: TextInputType.emailAddress,
                                    obscureText: false,
                                  ),
                                  const SizedBox(height: 16),
                                  _PremiumTextField(
                                    controller: passCtrl,
                                    label: 'Password',
                                    hint: 'Minimum 6 characters',
                                    prefix: Icons.lock_rounded,
                                    keyboardType: TextInputType.text,
                                    obscureText: hidePassword,
                                    suffix: IconButton(
                                      onPressed: () {
                                        setState(() {
                                          hidePassword = !hidePassword;
                                        });
                                      },
                                      icon: Icon(
                                        hidePassword
                                            ? Icons.visibility_off_rounded
                                            : Icons.visibility_rounded,
                                        color: _textMuted,
                                      ),
                                    ),
                                  ),
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 250),
                                    switchInCurve: Curves.easeOutCubic,
                                    switchOutCurve: Curves.easeInCubic,
                                    child: isLogin
                                        ? const SizedBox(
                                            key: ValueKey('login-mode'),
                                          )
                                        : Column(
                                            key: const ValueKey('signup-mode'),
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const SizedBox(height: 16),
                                              _PremiumTextField(
                                                controller: confirmCtrl,
                                                label: 'Confirm Password',
                                                hint: 'Re-enter password',
                                                prefix:
                                                    Icons.lock_reset_rounded,
                                                keyboardType:
                                                    TextInputType.text,
                                                obscureText: hideConfirm,
                                                suffix: IconButton(
                                                  onPressed: () {
                                                    setState(() {
                                                      hideConfirm =
                                                          !hideConfirm;
                                                    });
                                                  },
                                                  icon: Icon(
                                                    hideConfirm
                                                        ? Icons
                                                              .visibility_off_rounded
                                                        : Icons
                                                              .visibility_rounded,
                                                    color: _textMuted,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 18),
                                              const Text(
                                                'Select Role',
                                                style: TextStyle(
                                                  color: _textDark,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 15,
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: _RoleChoiceCard(
                                                      title: 'Guardian',
                                                      subtitle:
                                                          'Monitor & receive alerts',
                                                      icon:
                                                          Icons.shield_outlined,
                                                      selected:
                                                          selectedRole ==
                                                          'guardian',
                                                      onTap: () {
                                                        setState(() {
                                                          selectedRole =
                                                              'guardian';
                                                        });
                                                      },
                                                    ),
                                                  ),
                                                  const SizedBox(width: 12),
                                                  Expanded(
                                                    child: _RoleChoiceCard(
                                                      title: 'Victim',
                                                      subtitle:
                                                          'Share location & SOS',
                                                      icon: Icons
                                                          .person_outline_rounded,
                                                      selected:
                                                          selectedRole ==
                                                          'victim',
                                                      onTap: () {
                                                        setState(() {
                                                          selectedRole =
                                                              'victim';
                                                        });
                                                      },
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 18),
                                              _PremiumTextField(
                                                controller: phoneCtrl,
                                                label: 'Phone Number',
                                                hint: 'Enter phone number',
                                                prefix: Icons.watch_rounded,
                                                keyboardType:
                                                    TextInputType.phone,
                                                obscureText: false,
                                              ),
                                            ],
                                          ),
                                  ),
                                  if (errorText.isNotEmpty) ...[
                                    const SizedBox(height: 16),
                                    _ErrorBanner(message: errorText),
                                  ],
                                  const SizedBox(height: 24),
                                  _PrimaryButton(
                                    text: buttonText,
                                    loading: loading,
                                    onTap: loading ? null : _submit,
                                  ),
                                  const SizedBox(height: 12),
                                  Center(
                                    child: TextButton(
                                      onPressed: loading ? null : _toggleMode,
                                      style: TextButton.styleFrom(
                                        foregroundColor: _primary,
                                        textStyle: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                        ),
                                      ),
                                      child: Text(
                                        isLogin
                                            ? "Don't have an account? Sign Up"
                                            : 'Already have an account? Login',
                                      ),
                                    ),
                                  ),
                                ],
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
          ],
        ),
      ),
    );
  }
}

class _BackgroundLayer extends StatelessWidget {
  const _BackgroundLayer();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_AuthScreenState._bgTop, _AuthScreenState._bgBottom],
            ),
          ),
        ),
        Positioned(
          top: -60,
          left: -40,
          child: _GlowCircle(
            size: 220,
            color: _AuthScreenState._accent.withOpacity(0.22),
          ),
        ),
        Positioned(
          top: 90,
          right: -70,
          child: _GlowCircle(
            size: 230,
            color: _AuthScreenState._secondary.withOpacity(0.18),
          ),
        ),
        Positioned(
          bottom: -70,
          left: -30,
          child: _GlowCircle(
            size: 240,
            color: _AuthScreenState._primary.withOpacity(0.12),
          ),
        ),
      ],
    );
  }
}

class _GlowCircle extends StatelessWidget {
  final double size;
  final Color color;

  const _GlowCircle({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withOpacity(0)]),
        ),
      ),
    );
  }
}

class _TopArtwork extends StatelessWidget {
  final bool isLogin;

  const _TopArtwork({required this.isLogin});

  @override
  Widget build(BuildContext context) {
    final IconData centerIcon = isLogin
        ? Icons.lock_rounded
        : Icons.person_add_alt_1_rounded;

    return SizedBox(
      height: 150,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(double.infinity, 150),
            painter: _TopArtworkPainter(),
          ),
          Container(
            height: 94,
            width: 94,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  _AuthScreenState._primary,
                  _AuthScreenState._secondary,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: _AuthScreenState._primary.withOpacity(0.30),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, animation) {
                  return ScaleTransition(
                    scale: animation,
                    child: FadeTransition(opacity: animation, child: child),
                  );
                },
                child: Icon(
                  centerIcon,
                  key: ValueKey(centerIcon),
                  color: Colors.white,
                  size: 42,
                ),
              ),
            ),
          ),
          Positioned(
            left: 52,
            top: 36,
            child: _MiniBubble(
              icon: Icons.shield_rounded,
              color: _AuthScreenState._accent,
            ),
          ),
          Positioned(
            right: 60,
            top: 28,
            child: _MiniBubble(
              icon: Icons.watch_rounded,
              color: _AuthScreenState._secondary,
            ),
          ),
          Positioned(
            left: 80,
            bottom: 22,
            child: _MiniBubble(
              icon: Icons.location_on_rounded,
              color: _AuthScreenState._primary,
            ),
          ),
          Positioned(
            right: 84,
            bottom: 18,
            child: _MiniBubble(
              icon: Icons.lock_rounded,
              color: const Color(0xFF8E87FF),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniBubble extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _MiniBubble({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      width: 38,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.85),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.15),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Icon(icon, size: 20, color: color),
    );
  }
}

class _TopArtworkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint pinkPaint = Paint()
      ..color = const Color(0xFFFFD6EA).withOpacity(0.55)
      ..style = PaintingStyle.fill;

    final Paint purplePaint = Paint()
      ..color = const Color(0xFFDCCEFF).withOpacity(0.65)
      ..style = PaintingStyle.fill;

    final Paint softWhite = Paint()
      ..color = Colors.white.withOpacity(0.55)
      ..style = PaintingStyle.fill;

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.28, size.height * 0.46),
        width: 120,
        height: 72,
      ),
      pinkPaint,
    );

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.73, size.height * 0.42),
        width: 132,
        height: 78,
      ),
      purplePaint,
    );

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.50, size.height * 0.84),
        width: 220,
        height: 54,
      ),
      softWhite,
    );

    final Path linePath = Path()
      ..moveTo(size.width * 0.16, size.height * 0.70)
      ..quadraticBezierTo(
        size.width * 0.34,
        size.height * 0.52,
        size.width * 0.50,
        size.height * 0.68,
      )
      ..quadraticBezierTo(
        size.width * 0.68,
        size.height * 0.86,
        size.width * 0.86,
        size.height * 0.60,
      );

    final Paint linePaint = Paint()
      ..color = const Color(0xFFCFC8FF).withOpacity(0.75)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(linePath, linePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ModeSwitcher extends StatelessWidget {
  final bool isLogin;
  final ValueChanged<bool> onChanged;

  const _ModeSwitcher({required this.isLogin, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F1FD),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _AuthScreenState._border),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: isLogin ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              child: Container(
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    colors: [
                      _AuthScreenState._primary,
                      _AuthScreenState._secondary,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _AuthScreenState._primary.withOpacity(0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => onChanged(true),
                  child: Center(
                    child: Text(
                      'Login',
                      style: TextStyle(
                        color: isLogin
                            ? Colors.white
                            : _AuthScreenState._textDark,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => onChanged(false),
                  child: Center(
                    child: Text(
                      'Sign Up',
                      style: TextStyle(
                        color: isLogin
                            ? _AuthScreenState._textDark
                            : Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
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

class _PremiumTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData prefix;
  final TextInputType keyboardType;
  final bool obscureText;
  final Widget? suffix;

  const _PremiumTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.prefix,
    required this.keyboardType,
    required this.obscureText,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _AuthScreenState._textDark,
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          style: const TextStyle(
            color: _AuthScreenState._textDark,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              color: Color(0xFFAAAEC5),
              fontWeight: FontWeight.w500,
            ),
            filled: true,
            fillColor: Colors.white.withOpacity(0.86),
            prefixIcon: Icon(prefix, color: _AuthScreenState._primary),
            suffixIcon: suffix,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 18,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: const BorderSide(color: _AuthScreenState._border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: const BorderSide(
                color: _AuthScreenState._primary,
                width: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RoleChoiceCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 230),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFF2EDFF), Color(0xFFEAE4FF)],
                  )
                : null,
            color: selected ? null : Colors.white.withOpacity(0.82),
            border: Border.all(
              color: selected
                  ? _AuthScreenState._primary
                  : _AuthScreenState._border,
              width: selected ? 1.5 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: _AuthScreenState._primary.withOpacity(0.10),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 48,
                width: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: selected
                      ? _AuthScreenState._primary
                      : _AuthScreenState._primary.withOpacity(0.10),
                ),
                child: Icon(
                  icon,
                  color: selected ? Colors.white : _AuthScreenState._primary,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: const TextStyle(
                  color: _AuthScreenState._textDark,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: const TextStyle(
                  color: _AuthScreenState._textMuted,
                  fontWeight: FontWeight.w500,
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF2F0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF3C1BC)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: _AuthScreenState._error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: _AuthScreenState._error,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  final String text;
  final bool loading;
  final VoidCallback? onTap;

  const _PrimaryButton({
    required this.text,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = loading
        ? const [Color(0xFFB7BACC), Color(0xFFA4A8BC)]
        : const [_AuthScreenState._primary, _AuthScreenState._secondary];

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: colors.first.withOpacity(0.28),
              blurRadius: 22,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: SizedBox(
            width: double.infinity,
            height: 58,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
