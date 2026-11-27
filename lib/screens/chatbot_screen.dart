import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/api.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../services/repo.dart';
import '../widgets/common.dart';

class _Msg {
  final String text;
  final bool fromBot;
  const _Msg(this.text, this.fromBot);
}

/// Button-based FAQ chatbot. Questions and answers come from GET /api/ChatbotFaq,
/// which the admin manages in the web panel.
class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [
    const _Msg(
        'Hi! I am the barangay helper. Tap a question below and I will answer it.',
        true),
  ];
  List<Faq>? _faqs;
  String? _error;
  bool _typing = false; // the bot is "thinking"

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final l = await Repo.faqs();
      if (!mounted) return;
      setState(() {
        _faqs = l;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error =
          e is ApiException ? e.message : 'Could not load the questions.');
    }
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _ask(Faq f) async {
    if (_typing) return;
    setState(() {
      _msgs.add(_Msg(f.question, false));
      _typing = true; // show the three bouncing dots
    });
    _toBottom();

    // longer answers "take" a little longer, between 0.8 and 1.6 seconds
    final extra = f.answer.length * 4;
    await Future.delayed(
        Duration(milliseconds: 800 + (extra > 800 ? 800 : extra)));
    if (!mounted) return;

    setState(() {
      _typing = false;
      _msgs.add(_Msg(f.answer, true));
    });
    _toBottom();
  }

  @override
  Widget build(BuildContext context) {
    final count = _msgs.length + (_typing ? 1 : 0);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          TabHeader(
            title: 'Help & FAQ',
            subtitle: 'Barangay ${AppConfig.barangayName} helper',
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              itemCount: count,
              itemBuilder: (_, i) {
                if (i < _msgs.length) {
                  return _PopIn(
                    key: ValueKey('msg$i'),
                    fromLeft: _msgs[i].fromBot,
                    child: _bubble(_msgs[i]),
                  );
                }
                return const _PopIn(
                    key: ValueKey('typing'),
                    fromLeft: true,
                    child: _TypingBubble());
              },
            ),
          ),
          SafeArea(top: false, child: _suggestions()),
        ],
      ),
    );
  }

  Widget _suggestions() {
    if (_faqs == null && _error == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_faqs == null) {
      return ErrorState(message: _error!, onRetry: _load);
    }
    if (_faqs!.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text('No questions have been added yet.',
            style: GoogleFonts.poppins(fontSize: 13.5, color: AppColors.muted)),
      );
    }
    // No box, no border: the pills float over the chat background.
    // A soft fade at the top lets the messages slide away behind them.
    return Container(
      constraints: const BoxConstraints(maxHeight: 230),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.bg.withOpacity(0), AppColors.bg],
          stops: const [0, 0.18],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text('Suggested questions',
                style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted)),
          ),
          Flexible(
            child: AnimatedOpacity(
              // pills dim a little while the bot is answering
              opacity: _typing ? 0.45 : 1,
              duration: const Duration(milliseconds: 200),
              child: SingleChildScrollView(
                // room so the soft shadows are not cut off
                padding: const EdgeInsets.fromLTRB(2, 2, 2, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: [
                    for (final f in _faqs!)
                      _QuestionPill(
                        text: f.question,
                        enabled: !_typing,
                        onTap: () => _ask(f),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(_Msg m) {
    final bot = m.fromBot;
    final bubble = Container(
      constraints:
          BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bot ? Colors.white : AppColors.navy,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(bot ? 4 : 16),
          bottomRight: Radius.circular(bot ? 16 : 4),
        ),
        boxShadow: const [
          BoxShadow(
              color: Color(0x12000000), blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: Text(
        m.text,
        style: GoogleFonts.poppins(
            fontSize: 14,
            height: 1.45,
            color: bot ? AppColors.text : Colors.white),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            bot ? MainAxisAlignment.start : MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (bot) ...[const _BotAvatar(), const SizedBox(width: 8)],
          bubble,
        ],
      ),
    );
  }
}

/// One tappable suggested question: an oblong (stadium) pill that floats.
class _QuestionPill extends StatelessWidget {
  final String text;
  final bool enabled;
  final VoidCallback onTap;
  const _QuestionPill(
      {required this.text, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final maxW = MediaQuery.of(context).size.width - 36;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW, minHeight: 44),
      child: Material(
        color: Colors.white,
        elevation: 2,
        shadowColor: const Color(0x330B2D6B),
        shape: StadiumBorder(
          side: BorderSide(color: AppColors.navy.withOpacity(0.18)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.chat_bubble_outline_rounded,
                    size: 16, color: AppColors.gold),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                        fontSize: 13,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                        color: AppColors.navy),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BotAvatar extends StatelessWidget {
  const _BotAvatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration:
          const BoxDecoration(color: AppColors.navy, shape: BoxShape.circle),
      child: const Icon(Icons.support_agent_rounded,
          color: AppColors.gold, size: 18),
    );
  }
}

/// "Bot is typing..." bubble with three bouncing dots.
class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _dot(int i) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        // each dot starts a little later than the one before it
        var t = (_c.value - i * 0.18) % 1.0;
        if (t < 0) t += 1.0;
        final up = t < 0.4 ? (t / 0.4) : 0.0;
        final lift = up < 0.5 ? up * 2 : (1 - up) * 2; // 0 -> 1 -> 0
        return Transform.translate(
          offset: Offset(0, -6 * lift),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: Color.lerp(const Color(0xFFB8C3D6), AppColors.navy, lift),
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const _BotAvatar(),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomLeft: Radius.circular(4),
                bottomRight: Radius.circular(16),
              ),
              boxShadow: [
                BoxShadow(
                    color: Color(0x12000000),
                    blurRadius: 8,
                    offset: Offset(0, 2)),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [_dot(0), _dot(1), _dot(2)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Makes a bubble fade in while sliding up from its own side.
class _PopIn extends StatelessWidget {
  final bool fromLeft;
  final Widget child;
  const _PopIn({super.key, required this.fromLeft, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset((fromLeft ? -24 : 24) * (1 - v), 14 * (1 - v)),
          child: c,
        ),
      ),
      child: child,
    );
  }
}
