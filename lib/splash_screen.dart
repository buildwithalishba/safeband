import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_screen.dart';
import 'guardian_dashboard.dart';
import 'victim_dashboard.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _enterController;

  late final Animation<double> _fadeLogo;
  late final Animation<Offset> _slideLogo;
  late final Animation<double> _scaleLogo;

  late final Animation<double> _fadeText;

  late final AnimationController _loopController;
  late final Animation<double> _ringRotate;
  late final Animation<double> _pulse;

  static const Color _bgTop = Color(0xFF061A3A);
  static const Color _bgBottom = Color(0xFF031027);

  static const Color _accentCyan = Color(0xFF2EE6E6);
  static const Color _accentBlue = Color.fromARGB(255, 28, 99, 214);

  static const String _roleKey = 'last_user_role';

  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    );

    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    _slideLogo = Tween<Offset>(begin: const Offset(0, 0.60), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _enterController,
            curve: const Interval(0.08, 0.98, curve: Curves.easeOutQuart),
          ),
        );

    _fadeLogo = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _enterController,
        curve: const Interval(0.05, 0.75, curve: Curves.easeOut),
      ),
    );

    _scaleLogo = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _enterController,
        curve: const Interval(0.10, 0.90, curve: Curves.easeOutBack),
      ),
    );

    _fadeText = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _enterController,
        curve: const Interval(0.55, 1.0, curve: Curves.easeOut),
      ),
    );

    _enterController.forward();

    _ringRotate = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _loopController, curve: Curves.easeInOut),
    );

    _pulse = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.70,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 1.0,
          end: 0.70,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 50,
      ),
    ]).animate(_loopController);

    Future.delayed(const Duration(milliseconds: 2800), () async {
      if (!mounted) return;
      await _routeAfterSplash();
    });
  }

  Future<void> _saveLastRole(String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_roleKey, role);
  }

  Future<String?> _getLastRole() async {
    final prefs = await SharedPreferences.getInstance();
    final role = prefs.getString(_roleKey);

    if (role == null || role.trim().isEmpty) return null;
    return role.trim().toLowerCase();
  }

  Future<void> _navigateTo(Widget screen) async {
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  Future<void> _openScreenByRole(String role) async {
    if (role == 'guardian') {
      await _navigateTo(const GuardianDashboard());
      return;
    }

    if (role == 'victim') {
      await _navigateTo(const VictimDashboard());
      return;
    }

    await _navigateTo(const AuthScreen());
  }

  Future<void> _goToAuthScreen() async {
    await _navigateTo(const AuthScreen());
  }

  Future<void> _routeAfterSplash() async {
    final savedRole = await _getLastRole();

    try {
      final auth = FirebaseAuth.instance;
      final user = auth.currentUser;

      if (user == null) {
        if (savedRole != null) {
          await _openScreenByRole(savedRole);
          return;
        }

        await _goToAuthScreen();
        return;
      }

      try {
        final ref = FirebaseDatabase.instance
            .ref()
            .child('users')
            .child(user.uid);
        ref.keepSynced(true);

        final snapshot = await ref.get().timeout(const Duration(seconds: 2));

        if (snapshot.exists && snapshot.value is Map) {
          final raw = Map<Object?, Object?>.from(snapshot.value as Map);
          final role = (raw['role'] ?? '').toString().toLowerCase().trim();

          if (role == 'guardian' || role == 'victim') {
            await _saveLastRole(role);
            await _openScreenByRole(role);
            return;
          }
        }

        if (savedRole != null) {
          await _openScreenByRole(savedRole);
          return;
        }

        await _goToAuthScreen();
      } on TimeoutException {
        if (savedRole != null) {
          await _openScreenByRole(savedRole);
          return;
        }

        await _goToAuthScreen();
      } catch (_) {
        if (savedRole != null) {
          await _openScreenByRole(savedRole);
          return;
        }

        await _goToAuthScreen();
      }
    } catch (_) {
      if (savedRole != null) {
        await _openScreenByRole(savedRole);
        return;
      }

      await _goToAuthScreen();
    }
  }

  @override
  void dispose() {
    _enterController.dispose();
    _loopController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_enterController, _loopController]),
      builder: (context, _) {
        final ringAngle = _ringRotate.value * 2 * math.pi;

        return Scaffold(
          body: Stack(
            children: [
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [_bgTop, _bgBottom],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.center,
                child: Container(
                  height: 320,
                  width: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: _accentCyan.withOpacity(0.16 * _pulse.value),
                        blurRadius: 90,
                        spreadRadius: 12,
                      ),
                    ],
                  ),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SlideTransition(
                      position: _slideLogo,
                      child: FadeTransition(
                        opacity: _fadeLogo,
                        child: ScaleTransition(
                          scale: _scaleLogo,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Transform.scale(
                                scale: 1.0 + (0.035 * _pulse.value),
                                child: Transform.rotate(
                                  angle: ringAngle,
                                  child: Container(
                                    width: 190,
                                    height: 190,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [_accentBlue, _accentCyan],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: _accentCyan.withOpacity(
                                            0.20 * _pulse.value,
                                          ),
                                          blurRadius: 55,
                                          spreadRadius: 2,
                                        ),
                                      ],
                                    ),
                                    child: Center(
                                      child: Container(
                                        width: 172,
                                        height: 172,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.transparent,
                                          border: Border.all(
                                            color: Colors.white.withOpacity(
                                              0.10,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Image.asset(
                                'assets/images/logo.png',
                                height: 170,
                                width: 170,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) {
                                  return const Icon(
                                    Icons.location_on,
                                    size: 80,
                                    color: Colors.white,
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    FadeTransition(
                      opacity: _fadeText,
                      child: Column(
                        children: const [
                          Text(
                            'SafeBand',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Stay Safe. Stay Connected.',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFFB7C7E6),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 22,
                child: Opacity(
                  opacity: 0.85,
                  child: Text(
                    'Powered by SafeBand',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.55),
                      fontSize: 12,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
