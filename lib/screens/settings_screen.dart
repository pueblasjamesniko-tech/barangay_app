import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../services/auth_provider.dart';
import '../services/repo.dart';
import 'change_password_screen.dart';
import 'security_screen.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to log in again to use the app.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Log out')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final auth = context.read<AuthProvider>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    await auth.logout();
  }

  /// Step 1: bottom sheet that makes the person type DELETE.
  /// Step 2: a blocking spinner while the server removes the account.
  Future<void> _deleteAccount(BuildContext context) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _DeleteAccountSheet(),
    );
    if (ok != true || !context.mounted) return;

    final auth = context.read<AuthProvider>();
    final nav = Navigator.of(context);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
    final r = await Repo.deleteAccount();
    if (!context.mounted) return;
    nav.pop(); // close the spinner

    if (!r.ok) {
      showMsg(context, r.message, error: true);
      return;
    }
    nav.popUntil((route) => route.isFirst);
    await auth.logout(message: 'Your account was deleted.');
  }

  Future<void> _changePassword(BuildContext context) async {
    final done = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const ChangePasswordScreen()));
    if (done == true && context.mounted) {
      showMsg(context, 'Password changed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          TabHeader(
            title: 'Settings',
            subtitle: user == null ? null : '@${user.username}',
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _sectionLabel('Account & security'),
                Container(
                  decoration: cardDecoration(),
                  child: Column(
                    children: [
                      _tile(
                          Icons.lock_outline,
                          'Change password',
                          'Verify with a code sent to your email',
                          () => _changePassword(context)),
                      const Divider(height: 1),
                      _tile(
                          Icons.shield_outlined,
                          'Security & activity',
                          'See your devices and recent activity',
                          () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => const SecurityScreen()))),
                    ],
                  ),
                ),
                _sectionLabel('Session'),
                Container(
                  decoration: cardDecoration(),
                  child: _tile(Icons.logout, 'Log out',
                      'Sign out of this device', () => _logout(context)),
                ),
                // Far away from the everyday buttons on purpose.
                const SizedBox(height: 48),
                _DangerZone(onDelete: () => _deleteAccount(context)),
                // Developer info: never shown to residents in a release build.
                if (kDebugMode) ...[
                  const SizedBox(height: 20),
                  Center(
                    child: Text('Server: ${AppConfig.baseUrl}',
                        style: GoogleFonts.poppins(
                            fontSize: 11, color: AppColors.muted)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Text(text.toUpperCase(),
            style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: AppColors.muted)),
      );

  Widget _tile(
          IconData icon, String label, String subtitle, VoidCallback onTap) =>
      ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
              color: AppColors.navySoft,
              borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: AppColors.navy, size: 22),
        ),
        title: Text(label,
            style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.text)),
        subtitle: Text(subtitle,
            style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.muted)),
        trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
      );
}

/// A clearly separated red-outlined area. Not a list row, so it can never be
/// tapped by accident while scrolling through the normal settings.
class _DangerZone extends StatelessWidget {
  final VoidCallback onDelete;
  const _DangerZone({required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.softRed.withOpacity(0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.red.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: AppColors.red, size: 22),
              const SizedBox(width: 8),
              Text('Danger zone',
                  style: GoogleFonts.poppins(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.red)),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Deleting your account is permanent. You will no longer be able '
            'to log in, and it cannot be undone from the app.',
            style: GoogleFonts.poppins(
                fontSize: 13, height: 1.45, color: AppColors.text),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, size: 20),
              label: Text('Delete my account',
                  style: GoogleFonts.poppins(
                      fontSize: 14, fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.red,
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.red, width: 1.4),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Confirmation sheet: the red button stays disabled until the person types
/// DELETE. The safe choice ("Keep my account") is the big, easy button.
class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet();

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  final _c = TextEditingController();

  bool get _match => _c.text.trim().toUpperCase() == 'DELETE';

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // lifts the sheet above the keyboard
      padding: EdgeInsets.fromLTRB(
          20, 12, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                      color: AppColors.softRed, shape: BoxShape.circle),
                  child: const Icon(Icons.delete_forever_rounded,
                      color: AppColors.red, size: 32),
                ),
              ),
              const SizedBox(height: 14),
              Text('Delete your account?',
                  textAlign: TextAlign.center, style: AppText.heading),
              const SizedBox(height: 8),
              Text(
                'Your account will be removed and you will no longer be able '
                'to log in. This cannot be undone from the app.',
                textAlign: TextAlign.center,
                style: AppText.small,
              ),
              const SizedBox(height: 18),
              Text('Type DELETE to confirm', style: AppText.label),
              const SizedBox(height: 8),
              TextField(
                controller: _c,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                decoration: appInputDecoration(hint: 'DELETE'),
              ),
              const SizedBox(height: 18),
              PrimaryButton(
                label: 'Keep my account',
                onPressed: () => Navigator.of(context).pop(false),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed:
                      _match ? () => Navigator.of(context).pop(true) : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.red,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.border,
                    disabledForegroundColor: AppColors.muted,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text('Permanently delete account',
                      style: GoogleFonts.poppins(
                          fontSize: 14.5, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
