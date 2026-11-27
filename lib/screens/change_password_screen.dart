import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../services/auth_provider.dart';
import '../services/repo.dart';
import '../widgets/common.dart';

/// Change password with email OTP:
/// 1) send a 6-digit code to the account email
/// 2) enter the code
/// 3) choose the new password
/// Uses the same /api/ForgotPassword endpoints as the login screen, so the
/// server checks the code. Pops with `true` when the password was changed.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _form3 = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();

  late final String _email =
      context.read<AuthProvider>().user?.email.trim() ?? '';

  int _step = 1; // 1 = send code, 2 = enter code, 3 = new password
  bool _busy = false;
  String? _error;
  String? _info;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  /// j***@gmail.com
  String get _maskedEmail {
    final at = _email.indexOf('@');
    if (at < 2) return _email;
    final stars = (at - 1).clamp(2, 6).toInt();
    return '${_email.substring(0, 1)}${'*' * stars}${_email.substring(at)}';
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  // ---------- step 1: email the code ----------
  Future<void> _sendCode() async {
    if (_email.isEmpty) {
      setState(() => _error = 'We could not find the email on your account.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await Repo.forgotSendCode(_email);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _error = r.message;
      });
      return;
    }
    setState(() {
      _busy = false;
      _step = 2;
      _code.clear();
      _info = r.message;
    });
    _startCooldown();
  }

  // ---------- step 2: check the 6 digits ----------
  Future<void> _verify() async {
    final c = _code.text.trim();
    if (c.length != 6) {
      setState(() => _error = 'Enter all 6 digits');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await Repo.forgotVerifyCode(_email, c);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.ok) {
        _step = 3;
        _info = null;
      } else {
        _error = r.message;
      }
    });
  }

  // ---------- step 3: save the new password ----------
  Future<void> _save() async {
    if (!_form3.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await Repo.forgotReset(_email, _code.text.trim(), _pw.text);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _error = r.message;
        // wrong or expired code: go back to the code step
        if (r.message.toLowerCase().contains('code')) _step = 2;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  void _back() {
    if (_step == 1) {
      Navigator.of(context).pop(false);
    } else {
      setState(() {
        _step--;
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final subtitle = _step == 1
        ? 'Verify it is you'
        : _step == 2
            ? 'Enter the code from your email'
            : 'Choose a new password';
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          TabHeader(
            title: 'Change password',
            subtitle: subtitle,
            onBack: _busy ? null : _back,
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Step $_step of 3',
                      style: GoogleFonts.poppins(
                          fontSize: 12.5, color: AppColors.muted)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(child: _bar(true)),
                      const SizedBox(width: 6),
                      Expanded(child: _bar(_step >= 2)),
                      const SizedBox(width: 6),
                      Expanded(child: _bar(_step >= 3)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: cardDecoration(),
                    child: _step == 1
                        ? _stepSend()
                        : _step == 2
                            ? _stepCode()
                            : _stepPassword(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(bool on) => Container(
        height: 6,
        decoration: BoxDecoration(
          color: on ? AppColors.gold : AppColors.border,
          borderRadius: BorderRadius.circular(6),
        ),
      );

  Widget _icon(IconData i) => Center(
        child: Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(
              color: AppColors.navySoft, shape: BoxShape.circle),
          child: Icon(i, color: AppColors.navy, size: 30),
        ),
      );

  Widget _messages() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_info != null) ...[
            const SizedBox(height: 10),
            Text(_info!, style: AppText.caption),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_outline, size: 18, color: AppColors.red),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(_error!,
                      style: GoogleFonts.poppins(
                          fontSize: 13, color: AppColors.red)),
                ),
              ],
            ),
          ],
        ],
      );

  // ---------------- step 1 ----------------
  Widget _stepSend() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _icon(Icons.mark_email_unread_outlined),
        const SizedBox(height: 14),
        Text('Verify with your email',
            textAlign: TextAlign.center, style: AppText.heading),
        const SizedBox(height: 6),
        Text('For your security, we will send a 6-digit code to',
            textAlign: TextAlign.center, style: AppText.small),
        const SizedBox(height: 4),
        Text(_maskedEmail,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.navy)),
        _messages(),
        const SizedBox(height: 20),
        PrimaryButton(
            label: 'Send code',
            icon: Icons.arrow_forward,
            loading: _busy,
            onPressed: _sendCode),
      ],
    );
  }

  // ---------------- step 2 ----------------
  Widget _stepCode() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _icon(Icons.pin_outlined),
        const SizedBox(height: 14),
        Text('Enter the 6-digit code',
            textAlign: TextAlign.center, style: AppText.heading),
        const SizedBox(height: 6),
        Text('We sent it to $_maskedEmail',
            textAlign: TextAlign.center, style: AppText.small),
        const SizedBox(height: 16),
        TextFormField(
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: GoogleFonts.poppins(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: 12,
              color: AppColors.text),
          decoration:
              appInputDecoration(hint: '------').copyWith(counterText: ''),
          onFieldSubmitted: (_) => _busy ? null : _verify(),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: (_busy || _cooldown > 0) ? null : _sendCode,
            child: Text(
              _cooldown > 0 ? 'Resend code in ${_cooldown}s' : 'Resend code',
              style: GoogleFonts.poppins(
                  fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        _messages(),
        const SizedBox(height: 12),
        PrimaryButton(
            label: 'Verify code',
            icon: Icons.arrow_forward,
            loading: _busy,
            onPressed: _verify),
      ],
    );
  }

  // ---------------- step 3 ----------------
  Widget _stepPassword() {
    return Form(
      key: _form3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _icon(Icons.lock_reset),
          const SizedBox(height: 14),
          Text('Create your new password',
              textAlign: TextAlign.center, style: AppText.heading),
          const SizedBox(height: 18),
          const FieldLabel('New password', onDark: false),
          AppField(
            controller: _pw,
            hint: 'At least 8 characters',
            icon: Icons.lock_outline,
            password: true,
            onDark: false,
            validator: (v) => (v == null || v.length < 8)
                ? 'Password must be at least 8 characters'
                : null,
          ),
          const SizedBox(height: 14),
          const FieldLabel('Confirm new password', onDark: false),
          AppField(
            controller: _pw2,
            hint: 'Re-enter your new password',
            icon: Icons.lock_outline,
            password: true,
            onDark: false,
            validator: (v) => v != _pw.text ? 'Passwords do not match' : null,
          ),
          _messages(),
          const SizedBox(height: 20),
          PrimaryButton(
              label: 'Change password', loading: _busy, onPressed: _save),
        ],
      ),
    );
  }
}
