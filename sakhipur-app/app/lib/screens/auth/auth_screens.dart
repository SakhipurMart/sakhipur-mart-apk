import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../services/api.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';

Widget _header(String title, String sub) => Column(children: [
      const SizedBox(height: 28),
      const LogoMark(size: 76),
      const SizedBox(height: 10),
      const BrandTitle(size: 26),
      const SizedBox(height: 22),
      Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text(sub, style: const TextStyle(color: AppColors.muted)),
      const SizedBox(height: 22),
    ]);

// ---------------------------------------------------------------------------
// Login
// ---------------------------------------------------------------------------
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _pw = TextEditingController();
  bool _busy = false, _hide = true;

  Future<void> _login() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await AuthService.login(_id.text, _pw.text);
    } on ApiException catch (e) {
      if (mounted && e.message.isNotEmpty) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _google() async {
    setState(() => _busy = true);
    try {
      final needPhone = await AuthService.signInWithGoogle();
      if (needPhone && mounted) {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CompleteProfileScreen()));
      }
    } on ApiException catch (e) {
      if (mounted && e.message.isNotEmpty) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLang,
      builder: (_, __, ___) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Form(
              key: _form,
              child: Column(children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => setLang(appLang.value == 'bn' ? 'en' : 'bn'),
                    child: Text(appLang.value == 'bn' ? 'English' : 'বাংলা'),
                  ),
                ),
                _header(t('Welcome Back!'), t('Sign in to continue')),
                Field(
                  controller: _id,
                  label: t('Email or phone number'),
                  icon: Icons.person_outline,
                  keyboard: TextInputType.emailAddress,
                  validator: requiredValidator,
                  action: TextInputAction.next,
                ),
                const SizedBox(height: 12),
                Field(
                  controller: _pw,
                  label: t('Password'),
                  icon: Icons.lock_outline,
                  obscure: _hide,
                  validator: requiredValidator,
                  suffix: IconButton(
                    icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => const ForgotPasswordScreen())),
                    child: Text(t('Forgot password?')),
                  ),
                ),
                ElevatedButton(
                  onPressed: _busy ? null : _login,
                  child: _busy
                      ? const SizedBox(
                          height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                      : Text(t('Login')),
                ),
                const SizedBox(height: 18),
                Row(children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(t('or continue with'), style: const TextStyle(color: AppColors.muted)),
                  ),
                  const Expanded(child: Divider()),
                ]),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _google,
                  icon: const Text('G',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFDB4437))),
                  label: Text(t('Continue with Google')),
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.text, side: const BorderSide(color: Color(0xFFDCE5DE))),
                ),
                const SizedBox(height: 18),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(t("Don't have an account?")),
                  TextButton(
                    onPressed: () =>
                        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterScreen())),
                    child: Text(t('Register'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Register -> OTP
// ---------------------------------------------------------------------------
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _busy = false, _hide = true;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await Api.sendOtp(_email.text, 'register');
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => OtpScreen(
          email: _email.text.trim().toLowerCase(),
          purpose: 'register',
          name: _name.text.trim(),
          phone: normalizePhone(_phone.text)!,
          password: _pw.text,
        ),
      ));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Form(
            key: _form,
            child: Column(children: [
              Text(t('Create Account'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(t('Shop Local. Delivered to Your Door.'), style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 22),
              Field(
                  controller: _name,
                  label: t('Full name'),
                  icon: Icons.person_outline,
                  validator: (v) => (v == null || v.trim().length < 2) ? t('Enter your name') : null,
                  action: TextInputAction.next),
              const SizedBox(height: 12),
              Field(
                  controller: _phone,
                  label: t('Phone number'),
                  icon: Icons.phone_outlined,
                  keyboard: TextInputType.phone,
                  validator: (v) =>
                      normalizePhone(v ?? '') == null ? t('Enter a valid phone number (01XXXXXXXXX)') : null,
                  action: TextInputAction.next),
              const SizedBox(height: 12),
              Field(
                  controller: _email,
                  label: t('Email'),
                  icon: Icons.mail_outline,
                  keyboard: TextInputType.emailAddress,
                  validator: (v) => isValidEmail(v ?? '') ? null : t('Enter a valid email'),
                  action: TextInputAction.next),
              const SizedBox(height: 12),
              Field(
                controller: _pw,
                label: t('Password'),
                icon: Icons.lock_outline,
                obscure: _hide,
                validator: (v) => (v == null || v.length < 8) ? t('Password must be at least 8 characters') : null,
                action: TextInputAction.next,
                suffix: IconButton(
                  icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
              ),
              const SizedBox(height: 12),
              Field(
                  controller: _pw2,
                  label: t('Confirm password'),
                  icon: Icons.lock_outline,
                  obscure: _hide,
                  validator: (v) => v != _pw.text ? t('Passwords do not match') : null),
              const SizedBox(height: 22),
              ElevatedButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text(t('Send verification code')),
              ),
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(t('Already have an account?')),
                TextButton(onPressed: () => Navigator.pop(context), child: Text(t('Login'))),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

/// 6-digit code screen. purpose = 'register' | 'reset'
class OtpScreen extends StatefulWidget {
  final String email, purpose;
  final String? name, phone, password;
  const OtpScreen({
    super.key,
    required this.email,
    required this.purpose,
    this.name,
    this.phone,
    this.password,
  });
  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _code = TextEditingController();
  final _newPw = TextEditingController();
  bool _busy = false;
  int _left = 60;
  Timer? _timer;

  bool get _isReset => widget.purpose == 'reset';

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _left = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) {
        t.cancel();
      }
      if (mounted) setState(() => _left = _left > 0 ? _left - 1 : 0);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    try {
      await Api.sendOtp(widget.email, widget.purpose);
      _startTimer();
      if (mounted) toast(context, t('Send verification code'));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    }
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      toast(context, t('Enter the 6-digit code'), error: true);
      return;
    }
    if (_isReset && _newPw.text.length < 8) {
      toast(context, t('Password must be at least 8 characters'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      if (_isReset) {
        await Api.resetPassword(widget.email, code, _newPw.text);
        if (!mounted) return;
        toast(context, t('Password changed. Please login.'));
        Navigator.of(context).popUntil((r) => r.isFirst);
      } else {
        await Api.register(
          name: widget.name!,
          phone: widget.phone!,
          email: widget.email,
          password: widget.password!,
          code: code,
        );
        await AuthService.loginAfterRegister(widget.email, widget.password!);
        if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      }
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(children: [
            const SizedBox(height: 10),
            const Icon(Icons.mark_email_read_outlined, size: 64, color: AppColors.green),
            const SizedBox(height: 14),
            Text(_isReset ? t('Reset password') : t('Verify your email'),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('${t('Enter the 6-digit code sent to')}\n${widget.email}',
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, height: 1.4)),
            const SizedBox(height: 4),
            Text(t('Code expires in 5 minutes'), style: const TextStyle(color: AppColors.orange, fontSize: 12.5)),
            const SizedBox(height: 22),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, letterSpacing: 10, fontWeight: FontWeight.w800),
              decoration: const InputDecoration(counterText: '', hintText: '------'),
            ),
            if (_isReset) ...[
              const SizedBox(height: 12),
              Field(controller: _newPw, label: t('New password'), icon: Icons.lock_outline, obscure: true),
            ],
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _busy ? null : _verify,
              child: _busy
                  ? const SizedBox(
                      height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : Text(_isReset ? t('Set new password') : t('Verify')),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: _left == 0 ? _resend : null,
              child: Text(_left == 0 ? t('Resend code') : '${t('Resend in')} ${num2(_left)}s'),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Forgot password
// ---------------------------------------------------------------------------
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _email = TextEditingController();
  bool _busy = false;

  Future<void> _send() async {
    if (!isValidEmail(_email.text)) {
      toast(context, t('Enter a valid email'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.sendOtp(_email.text, 'reset');
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => OtpScreen(email: _email.text.trim().toLowerCase(), purpose: 'reset'),
      ));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(backgroundColor: Colors.white),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Icon(Icons.lock_reset, size: 64, color: AppColors.green),
            const SizedBox(height: 14),
            Text(t('Reset password'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(t('Enter your email and we will send a code'),
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 24),
            Field(
                controller: _email,
                label: t('Email'),
                icon: Icons.mail_outline,
                keyboard: TextInputType.emailAddress),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _busy ? null : _send,
              child: _busy
                  ? const SizedBox(
                      height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : Text(t('Send verification code')),
            ),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
// Google users must add a phone number (needed for delivery)
// ---------------------------------------------------------------------------
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});
  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _phone = TextEditingController();
  bool _busy = false;

  Future<void> _save() async {
    final p = normalizePhone(_phone.text);
    if (p == null) {
      toast(context, t('Enter a valid phone number (01XXXXXXXXX)'), error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await AuthService.savePhone(p);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) toast(context, t('Something went wrong. Please try again.'), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(backgroundColor: Colors.white, automaticallyImplyLeading: false),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Icon(Icons.phone_android, size: 60, color: AppColors.green),
            const SizedBox(height: 14),
            Text(t('Complete your profile'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(t('We need your phone number for delivery'), style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 24),
            Field(controller: _phone, label: t('Phone number'), icon: Icons.phone_outlined, keyboard: TextInputType.phone),
            const SizedBox(height: 18),
            ElevatedButton(onPressed: _busy ? null : _save, child: Text(t('Continue'))),
          ]),
        ),
      );
}
