import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/api.dart';
import '../core/json.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class _DeviceItem {
  final String name;
  final DateTime signedInAt;
  final DateTime lastActiveAt;
  final bool isCurrent;

  _DeviceItem(Map<String, dynamic> j)
      : name = asStr(j['devicename'], 'Unknown device'),
        signedInAt = asDate(j['signedinat']),
        lastActiveAt = asDate(j['lastactiveat']),
        isCurrent = asBool(j['iscurrent']);
}

class _ActivityItem {
  final String category;
  final String details;
  final String ip;
  final bool failed;
  final DateTime at;

  _ActivityItem(Map<String, dynamic> j)
      : category = asStr(j['category']),
        details = asStr(j['details']),
        ip = asStr(j['ipaddress']),
        failed = asBool(j['isfailed']),
        at = asDate(j['createdat']);
}

/// Settings > Security & activity
/// Shows where the account is logged in and what happened on the account.
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  bool _loading = true;
  String? _error;
  List<_DeviceItem> _devices = [];
  List<_ActivityItem> _activity = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final api = ApiClient.instance;
    final res = await Future.wait([
      api.get('/api/Security/devices'),
      api.get('/api/Security/activity?limit=50'),
    ]);
    if (!mounted) return;
    final d = res[0];
    final a = res[1];
    if (!d.ok || !a.ok) {
      setState(() {
        _loading = false;
        _error = !d.ok ? d.message : a.message;
      });
      return;
    }
    setState(() {
      _devices = (d.data is List ? d.data as List : const [])
          .map((e) => _DeviceItem(e as Map<String, dynamic>))
          .toList();
      _activity = (a.data is List ? a.data as List : const [])
          .map((e) => _ActivityItem(e as Map<String, dynamic>))
          .toList();
      _loading = false;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          TabHeader(
            title: 'Security & activity',
            subtitle: 'Where you are logged in and what happened',
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                      fontSize: 13, color: AppColors.muted)),
              const SizedBox(height: 12),
              TextButton(onPressed: _load, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _sectionTitle('Logged-in device'),
          if (_devices.isEmpty)
            _emptyCard('No active login was found.')
          else
            for (final d in _devices) _deviceCard(d),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 16),
            child: Text(
              'Your account can only be logged in on one device at a time.',
              style: AppText.caption,
            ),
          ),
          _sectionTitle('Recent activity'),
          if (_activity.isEmpty)
            _emptyCard('No activity yet.')
          else
            Container(
              decoration: cardDecoration(),
              child: Column(
                children: [
                  for (var i = 0; i < _activity.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _activityTile(_activity[i]),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.softGold,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline,
                    size: 18, color: AppColors.goldDark),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'See something you do not recognize? Change your password right away.',
                    style: GoogleFonts.poppins(
                        fontSize: 12, color: AppColors.goldDark),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
        child: Text(t, style: AppText.heading),
      );

  Widget _emptyCard(String text) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: cardDecoration(),
        child: Text(text,
            style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.muted)),
      );

  Widget _deviceCard(_DeviceItem d) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: cardDecoration(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.softBlue,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.smartphone, color: AppColors.navy),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(d.name,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.text)),
                      ),
                      if (d.isCurrent) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.softGreen,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text('This device',
                              style: GoogleFonts.poppins(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.green)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                      'Signed in ${DateFormat('MMM d, y - h:mm a').format(d.signedInAt)}',
                      style: AppText.caption),
                  Text('Last active ${timeAgo(d.lastActiveAt)}',
                      style: AppText.caption),
                ],
              ),
            ),
          ],
        ),
      );

  IconData _iconFor(_ActivityItem a) {
    final t = a.details.toLowerCase();
    if (t.contains('signed out')) return Icons.logout;
    if (a.failed || t.contains('blocked') || t.contains('locked')) {
      return Icons.warning_amber_rounded;
    }
    if (t.contains('signed in')) return Icons.login;
    if (t.contains('password')) return Icons.lock_outline;
    if (t.contains('photo')) return Icons.photo_camera_outlined;
    if (t.contains('profile')) return Icons.person_outline;
    if (t.contains('complaint')) return Icons.edit_note;
    if (t.contains('deleted')) return Icons.delete_outline;
    return Icons.history;
  }

  Widget _activityTile(_ActivityItem a) {
    final bad = a.failed || a.details.toLowerCase().contains('blocked');
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: bad ? AppColors.softRed : AppColors.softBlue,
        child: Icon(_iconFor(a),
            size: 20, color: bad ? AppColors.red : AppColors.navy),
      ),
      title: Text(a.details,
          style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: bad ? AppColors.red : AppColors.text)),
      subtitle: Text(
        '${timeAgo(a.at)}${a.ip.isEmpty ? '' : '  -  IP ${a.ip}'}',
        style: AppText.caption,
      ),
    );
  }
}
