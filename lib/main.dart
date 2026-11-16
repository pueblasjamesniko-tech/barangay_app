import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/api.dart';
import 'core/theme.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/auth_provider.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final auth = AuthProvider();

  // Any request that returns 401 means the login is no longer valid
  // (token expired after 60 minutes, or the account was opened on another phone).
  // Log out, close every open screen and show the login screen.
  ApiClient.instance.onUnauthorized = () {
    auth.logout(
        message: 'You were logged out. Your session expired or your account '
            'was opened on another device. Please log in again.');
    navigatorKey.currentState?.popUntil((r) => r.isFirst);
  };

  await auth.init();

  runApp(ChangeNotifierProvider<AuthProvider>.value(
    value: auth,
    child: const BarangayApp(),
  ));
}

class BarangayApp extends StatelessWidget {
  const BarangayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MaguikayConnect',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: buildTheme(),
      builder: (context, child) {
        // Respect the phone's text-size setting, but not so big that the layout breaks.
        final mq = MediaQuery.of(context);
        final scaled = mq.copyWith(
          textScaler: mq.textScaler.clamp(
            minScaleFactor: 1.0,
            maxScaleFactor: 1.25,
          ),
        );
        // In Chrome the app is shown as a phone-width column.
        return IdleGuard(
          child: MediaQuery(
            data: scaled,
            child: ColoredBox(
              color: const Color(0xFFE3E8F0),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
      home: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          if (!auth.ready) {
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          }
          if (auth.token == null) return const LoginScreen();
          return HomeShell(key: ValueKey(auth.user?.userId));
        },
      ),
    );
  }
}

/// Logs the resident out when the app is left alone.
///  - no touch for [idleLimit] while the app is open
///  - or the app stayed in the background longer than [backgroundLimit]
class IdleGuard extends StatefulWidget {
  final Widget child;
  const IdleGuard({super.key, required this.child});

  @override
  State<IdleGuard> createState() => _IdleGuardState();
}

class _IdleGuardState extends State<IdleGuard> with WidgetsBindingObserver {
  // TIP: change idleLimit to Duration(seconds: 20) while testing
  static const idleLimit = Duration(minutes: 5);
  static const backgroundLimit = Duration(minutes: 2);

  Timer? _timer;
  DateTime? _leftAt;
  DateTime _lastTouch = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restart();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  void _restart() {
    _timer?.cancel();
    _timer = Timer(
      idleLimit,
      () => _lock('You were logged out after '
          '${idleLimit.inMinutes > 0 ? '${idleLimit.inMinutes} minutes' : '${idleLimit.inSeconds} seconds'}'
          ' of inactivity. Please log in again.'),
    );
  }

  // every touch / scroll restarts the countdown (at most once per second)
  void _touch() {
    final now = DateTime.now();
    if (now.difference(_lastTouch) < const Duration(seconds: 1)) return;
    _lastTouch = now;
    _restart();
  }

  void _lock(String message) {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    if (auth.token == null) return; // not logged in: nothing to lock
    navigatorKey.currentState?.popUntil((r) => r.isFirst);
    auth.logout(message: message);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      if (left != null && DateTime.now().difference(left) > backgroundLimit) {
        _lock('You were logged out because the app was left in the '
            'background. Please log in again.');
      } else {
        _restart();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _touch(),
      onPointerMove: (_) => _touch(),
      child: widget.child,
    );
  }
}
