import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/lumiere_logo.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..forward();

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1650), () {
      if (!mounted) return;
      final done = ref.read(onboardingDoneProvider);
      context.go(done ? '/home' : '/onboarding');
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.15),
            radius: 1.0,
            colors: [
              AppColors.burgundy.withValues(alpha: context.isDark ? 0.38 : 0.14),
              Theme.of(context).scaffoldBackgroundColor,
            ],
          ),
        ),
        child: Center(
          child: FadeTransition(
            opacity: CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.90, end: 1.0).animate(
                CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const LumiereLogo(size: 88),
                  const SizedBox(height: 22),
                  Text(
                    'LUMIERE',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 8,
                      color: context.accentGold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'IMMERSIVE 3D CINEMA',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 3.4,
                      color: context.mutedText,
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

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _isSignUp = false;
  bool _usePhone = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final repo = ref.read(cinemaRepositoryProvider);
    final email = _emailCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final name = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : (email.isNotEmpty ? email.split('@').first : 'Cinema Guest');

    if (!_usePhone && (email.isEmpty || !email.contains('@'))) {
      setState(() => _error = 'Please enter a valid email address.');
      return;
    }
    if (_usePhone && phone.length < 8) {
      setState(() => _error = 'Please enter a valid mobile number.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (repo.isConfigured && !_usePhone) {
        if (_isSignUp) {
          await repo.signUpEmail(email, _passCtrl.text, name);
        } else {
          await repo.signInEmail(email, _passCtrl.text);
        }
      } else {
        // Persist local signed-in session smoothly when backend credentials aren't configured
        await ref.read(localUserProvider.notifier).save(
              LocalUserProfile(
                name: name,
                email: _usePhone ? '$phone@phone.lumiere' : email,
                phone: _usePhone ? phone : null,
              ),
            );
      }
      if (mounted) context.go('/home');
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isSignUp ? 'Create Account' : 'Sign In')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            const Center(child: LumiereLogo(size: 64)),
            const SizedBox(height: 18),
            const Text(
              'Welcome to Lumiere',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Sign in to save your seats, favorite theaters, and QR tickets.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.mutedText, fontSize: 13.5),
            ),
            const SizedBox(height: 22),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, icon: Icon(Icons.email_outlined, size: 16), label: Text('Email')),
                ButtonSegment(value: true, icon: Icon(Icons.phone_android_rounded, size: 16), label: Text('Phone')),
              ],
              selected: {_usePhone},
              onSelectionChanged: (s) => setState(() => _usePhone = s.first),
            ),
            const SizedBox(height: 18),
            if (_isSignUp) ...[
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.person_outline_rounded)),
              ),
              const SizedBox(height: 14),
            ],
            if (_usePhone)
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Mobile Number (+91)', prefixIcon: Icon(Icons.phone_outlined)),
              )
            else ...[
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email Address', prefixIcon: Icon(Icons.email_outlined)),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _passCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock_outline_rounded)),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
            ],
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_usePhone ? 'CONTINUE WITH PHONE' : (_isSignUp ? 'CREATE ACCOUNT' : 'SIGN IN')),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => context.go('/home'),
              child: const Text('CONTINUE AS GUEST'),
            ),
            TextButton(
              onPressed: () => setState(() => _isSignUp = !_isSignUp),
              child: Text(
                _isSignUp ? 'Already have an account? Sign in' : 'New to Lumiere? Create account',
                style: TextStyle(color: context.accentGold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
