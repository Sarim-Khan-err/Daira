import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'theme.dart';
import 'providers/providers.dart';
import 'screens/main_shell.dart';
import 'screens/auth/auth_screens.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/profile/follow_screens.dart';
import 'screens/leaderboard/leaderboard_screen.dart';
import 'screens/notifications/notifications_screen.dart';
import 'screens/challenges/group_challenges.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ProviderScope(child: DairaApp()));
}

class DairaApp extends ConsumerWidget {
  const DairaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'DAIRA',
      debugShowCheckedModeBanner: false,
      theme: DairaTheme.dark,
      routes: {
        '/login':         (_) => const LoginScreen(),
        '/register':      (_) => const RegisterScreen(),
        '/home':          (_) => const MainShell(),
        '/onboarding':    (_) => const OnboardingScreen(),
        '/leaderboard':   (_) => const LeaderboardScreen(),
        '/notifications': (_) => const NotificationsScreen(),
        '/invites':       (_) => const PendingInvitesScreen(),
      },
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case '/profile':
            final uid = settings.arguments as String?;
            if (uid == null) return null;
            return MaterialPageRoute(builder: (_) => ProfileScreen(uid: uid));
          case '/followers':
            final uid = settings.arguments as String?;
            if (uid == null) return null;
            return MaterialPageRoute(builder: (_) => FollowersScreen(uid: uid));
          case '/following':
            final uid = settings.arguments as String?;
            if (uid == null) return null;
            return MaterialPageRoute(builder: (_) => FollowingScreen(uid: uid));
          default:
            return null;
        }
      },
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends ConsumerWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    return authState.when(
      data: (user) => user != null ? const _OnboardingGate() : const LoginScreen(),
      loading: () => const _SplashScreen(),
      error: (_, __) => const Scaffold(
        backgroundColor: DairaTheme.bg,
        body: Center(child: Text('Could not connect. Please restart.',
            style: TextStyle(color: DairaTheme.textSecondary), textAlign: TextAlign.center)),
      ),
    );
  }
}

class _OnboardingGate extends StatefulWidget {
  const _OnboardingGate();
  @override
  State<_OnboardingGate> createState() => _OnboardingGateState();
}

class _OnboardingGateState extends State<_OnboardingGate> {
  bool? _done;
  @override
  void initState() {
    super.initState();
    hasCompletedOnboarding().then((done) {
      if (mounted) setState(() => _done = done);
    });
  }
  @override
  Widget build(BuildContext context) {
    if (_done == null) return const _SplashScreen();
    return _done! ? const MainShell() : const OnboardingScreen();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();
  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: DairaTheme.bg,
    body: Center(child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('daira', style: TextStyle(color: DairaTheme.accent, fontSize: 40,
            fontWeight: FontWeight.w800, letterSpacing: -1.5)),
        SizedBox(height: 32),
        CircularProgressIndicator(color: DairaTheme.accent, strokeWidth: 2),
      ],
    )),
  );
}
