import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/api.dart';
import '../core/bus.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/auth_provider.dart';
import '../services/notif_provider.dart';
import '../services/repo.dart';
import '../widgets/common.dart';
import '../widgets/feed_card.dart';
import 'announcements_screen.dart';
import 'create_post_screen.dart';
import 'requests_tab.dart';

class HomeTab extends StatefulWidget {
  /// Switches the bottom tab: 0 Home, 1 Community, 2 My Reports, 3 Alerts, 4 Profile.
  final void Function(int) onGoto;
  const HomeTab({super.key, required this.onGoto});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  Profile? _profile;
  List<Announcement>? _ann;
  List<Complaint> _mine = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    refreshBus.addListener(_load);
  }

  @override
  void dispose() {
    refreshBus.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final myId = context.read<AuthProvider>().user?.userId;
    try {
      final ann = await Repo.announcements();
      final p = await Repo.profile();
      var mine = _mine;
      try {
        final all = await Repo.complaints();
        mine = all.where((c) => c.userId == myId).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      } catch (_) {
        // the "latest report" card just keeps what it had
      }
      if (!mounted) return;
      setState(() {
        _ann = ann;
        _profile = p;
        _mine = mine;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (_ann == null) {
        setState(() => _error =
            e is ApiException ? e.message : 'Could not load the home screen.');
      }
    }
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }

  void _report() => openReportFlow(context, widget.onGoto);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final name = _profile?.fullName ?? auth.user?.fullName ?? '';

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          _Reveal(
              key: const ValueKey('hero'),
              order: 0,
              dy: -14,
              child: _hero(name)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _error != null && _ann == null
                  ? [
                      const SizedBox(height: 24),
                      ErrorState(message: _error!, onRetry: _load),
                    ]
                  : _sections(),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- top part ----------------

  Widget _hero(String name) {
    final top = MediaQuery.of(context).padding.top;
    final trimmed = name.trim();
    final first = trimmed.isEmpty ? '' : trimmed.split(RegExp(r'\s+')).first;
    return Container(
      padding: EdgeInsets.fromLTRB(20, top + 16, 20, 22),
      decoration: const BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => widget.onGoto(4),
                child: Avatar(
                    path: _profile?.profilePicturePath, name: name, radius: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$_greeting,',
                        style: GoogleFonts.poppins(
                            fontSize: 14, color: const Color(0xFFDCE4F5))),
                    Text(
                      first.isEmpty ? 'Welcome' : first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.2),
                    ),
                  ],
                ),
              ),
              Consumer<NotifProvider>(
                builder: (_, n, __) => Container(
                  decoration: const BoxDecoration(
                      color: Color(0x26FFFFFF), shape: BoxShape.circle),
                  child: IconButton(
                    tooltip: 'Alerts',
                    onPressed: () => widget.onGoto(3),
                    icon: Badge(
                      isLabelVisible: n.unread > 0,
                      backgroundColor: AppColors.red,
                      textColor: Colors.white,
                      label: Text(n.unread > 9 ? '9+' : '${n.unread}'),
                      child: const Icon(Icons.notifications_none_rounded,
                          color: Colors.white, size: 26),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0x1FFFFFFF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.location_on_rounded,
                    size: 16, color: AppColors.gold),
                const SizedBox(width: 6),
                Text('Barangay Maguikay, Mandaue City',
                    style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: Colors.white)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 14,
                    offset: Offset(0, 6)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(
                          color: AppColors.softGold, shape: BoxShape.circle),
                      child: const Icon(Icons.campaign_rounded,
                          color: AppColors.goldDark, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Have a concern?', style: AppText.heading),
                          Text(
                              'Tell the barangay what is happening in your area.',
                              style: AppText.small),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: 'Report a concern',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: _report,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- sections below ----------------

  List<Widget> _sections() {
    return [
      if (_mine.isNotEmpty)
        _Reveal(
          key: const ValueKey('reports'),
          order: 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle('Your reports at a glance',
                  actionLabel: 'See all', onAction: () => widget.onGoto(2)),
              _stats(),
              const SizedBox(height: 14),
              RequestTile(complaint: _mine.first),
            ],
          ),
        ),
      _Reveal(
        key: const ValueKey('news'),
        order: 2,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle('Latest announcement',
                actionLabel: 'See all',
                onAction: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const AnnouncementsScreen()))),
            _latestAnnouncement(),
          ],
        ),
      ),
      _Reveal(
        key: const ValueKey('office'),
        order: 3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle('Barangay office'),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _info(Icons.phone_outlined, 'Phone', AppConfig.contactNumber,
                      copy: true),
                  const Divider(height: 22),
                  _info(Icons.mail_outline, 'Email', AppConfig.contactEmail,
                      copy: true),
                  const Divider(height: 22),
                  _info(
                      Icons.access_time, 'Office hours', AppConfig.officeHours),
                ],
              ),
            ),
          ],
        ),
      ),
    ];
  }

  Widget _stats() {
    int count(ReportStage st) =>
        _mine.where((c) => stageOf(c.status) == st).length;
    return Row(
      children: [
        Expanded(
          child: _Stat(
            value: count(ReportStage.pending),
            label: 'Pending',
            bg: AppColors.softGold,
            fg: AppColors.goldDark,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Stat(
            value: count(ReportStage.inProgress),
            label: 'In progress',
            bg: AppColors.softBlue,
            fg: AppColors.navy,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _Stat(
            value: count(ReportStage.resolved),
            label: 'Resolved',
            bg: AppColors.softGreen,
            fg: AppColors.green,
          ),
        ),
      ],
    );
  }

  Widget _latestAnnouncement() {
    if (_ann == null) return const SkeletonCards(count: 1);
    if (_ann!.isEmpty) {
      return AppCard(
        child: Text('No announcements yet.', style: AppText.small),
      );
    }
    return FeedCard(item: FeedItem.fromAnnouncement(_ann!.first));
  }

  Widget _info(IconData icon, String label, String value, {bool copy = false}) {
    final row = Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
              color: AppColors.navySoft, shape: BoxShape.circle),
          child: Icon(icon, color: AppColors.navy, size: 21),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.caption),
              Text(value,
                  style: GoogleFonts.poppins(
                      fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        if (copy)
          const Icon(Icons.copy_rounded, size: 18, color: AppColors.muted),
      ],
    );
    if (!copy) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: value));
        if (mounted) showMsg(context, '$label copied');
      },
      child: row,
    );
  }
}

class _Stat extends StatelessWidget {
  final int value;
  final String label;
  final Color bg;
  final Color fg;
  const _Stat({
    required this.value,
    required this.label,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: 0, end: value),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (_, v, __) => Text('$v',
                style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: fg,
                    height: 1.1)),
          ),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                  fontSize: 12.5, fontWeight: FontWeight.w600, color: fg)),
        ],
      ),
    );
  }
}

/// Fades and slides a block into place. `order` makes blocks appear one
/// after another (each waits 90 ms longer than the one before it).
class _Reveal extends StatefulWidget {
  final int order;
  final double dy;
  final Widget child;
  const _Reveal({
    super.key,
    required this.order,
    required this.child,
    this.dy = 22,
  });

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 520));
  late final Animation<double> _a =
      CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 90 * widget.order), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _a,
      builder: (_, child) => Opacity(
        opacity: _a.value,
        child: Transform.translate(
          offset: Offset(0, widget.dy * (1 - _a.value)),
          child: child,
        ),
      ),
      child: SizedBox(width: double.infinity, child: widget.child),
    );
  }
}
