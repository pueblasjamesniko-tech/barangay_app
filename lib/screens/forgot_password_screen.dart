import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme.dart';
import '../services/repo.dart';
import '../widgets/common.dart';

/// Forgot password: email -> 6-digit code from email -> new password.
class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _f1 = GlobalKey<FormState>();
  final _f3 = GlobalKey<FormState>();
  late final TextEditingController _email =
      TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();

  int _step = 1; // 1 = email, 2 = code, 3 = new password
  bool _busy = false;
  String? _error;
  String? _info;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_email, _code, _pw, _pw2]) {
      c.dispose();
    }
    super.dispose();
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

  // ---------- step 1: ask the API to email a code ----------
  Future<void> _sendCode({bool resend = false}) async {
    if (!resend && !_f1.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await Repo.forgotSendCode(_email.text.trim());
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
      _info = r.message; // the API always says the same thing, on purpose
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
    final r = await Repo.forgotVerifyCode(_email.text.trim(), c);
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
  Future<void> _reset() async {
    if (!_f3.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final r =
        await Repo.forgotReset(_email.text.trim(), _code.text.trim(), _pw.text);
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
    setState(() => _busy = false);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Password changed'),
        content: const Text(
            'Your password was changed. Please log in with your new password.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  void _back() {
    if (_step == 1) {
      Navigator.of(context).pop();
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
        ? 'Enter the email you used to register.'
        : _step == 2
            ? 'Enter the 6-digit code we sent to your email.'
            : 'Choose a new password.';
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: _busy ? null : _back,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.arrow_back,
                          color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        _step == 1 ? 'Back to login' : 'Back',
                        style: GoogleFonts.poppins(
                            color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Text.rich(
                  TextSpan(
                    style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700),
                    children: const [
                      TextSpan(text: 'Reset your '),
                      TextSpan(
                          text: 'password',
                          style: TextStyle(color: AppColors.gold)),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(subtitle,
                    style: GoogleFonts.poppins(
                        color: Color(0xFFDCE4F5), fontSize: 13.5)),
                const SizedBox(height: 14),
                Text('Step $_step of 3',
                    style: GoogleFonts.poppins(
                        color: Color(0xFFDCE4F5), fontSize: 12.5)),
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
                const SizedBox(height: 22),
                if (_step == 1) _stepEmail(),
                if (_step == 2) _stepCode(),
                if (_step == 3) _stepPassword(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bar(bool on) => Container(
        height: 6,
        decoration: BoxDecoration(
          color: on ? AppColors.gold : const Color(0x33FFFFFF),
          borderRadius: BorderRadius.circular(6),
        ),
      );

  Widget _messages() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_info != null) ...[
            const SizedBox(height: 12),
            Text(_info!,
                style:
                    GoogleFonts.poppins(color: Colors.white70, fontSize: 11.5)),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                style: GoogleFonts.poppins(
                    color: AppColors.errorOnDark, fontSize: 13.5)),
          ],
        ],
      );

  // ---------------- step 1 ----------------
  Widget _stepEmail() {
    return Form(
      key: _f1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('Email address', onDark: true),
          AppField(
            controller: _email,
            hint: 'name@gmail.com',
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              final s = (v ?? '').trim();
              if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) {
                return 'Enter a valid email address';
              }
              return null;
            },
          ),
          _messages(),
          const SizedBox(height: 22),
          PrimaryButton(
              label: 'Send code',
              icon: Icons.arrow_forward,
              loading: _busy,
              onPressed: _sendCode),
        ],
      ),
    );
  }

  // ---------------- step 2 ----------------
  Widget _stepCode() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_email.text.trim(),
            style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 14),
        const FieldLabel('6-digit code', onDark: true),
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
          decoration: appInputDecoration(hint: '------', onDark: true),
          onFieldSubmitted: (_) => _busy ? null : _verify(),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed:
                (_busy || _cooldown > 0) ? null : () => _sendCode(resend: true),
            child: Text(
              _cooldown > 0 ? 'Resend code in ${_cooldown}s' : 'Resend code',
              style: GoogleFonts.poppins(
                  color: _cooldown > 0 ? Color(0xFFB6C2DA) : AppColors.gold,
                  fontSize: 12,
                  fontWeight: FontWeight.w600),
            ),
          ),
        ),
        _messages(),
        const SizedBox(height: 16),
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
      key: _f3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('New password', onDark: true),
          AppField(
            controller: _pw,
            hint: 'At least 8 characters',
            icon: Icons.lock_outline,
            password: true,
            validator: (v) => (v == null || v.length < 8)
                ? 'Password must be at least 8 characters'
                : null,
          ),
          const SizedBox(height: 14),
          const FieldLabel('Confirm new password', onDark: true),
          AppField(
            controller: _pw2,
            hint: 'Re-enter your new password',
            icon: Icons.lock_outline,
            password: true,
            validator: (v) => v != _pw.text ? 'Passwords do not match' : null,
          ),
          _messages(),
          const SizedBox(height: 22),
          PrimaryButton(
              label: 'Change password', loading: _busy, onPressed: _reset),
        ],
      ),
    );
  }
}
