import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';

import 'api_service.dart';
import 'offline_sync_service.dart';
import 'notification_service.dart';

const purple = Color(0xFF6945D8);
const lavender = Color(0xFFA678EE);
const pink = Color(0xFFF3A9CF);
const background = Color(0xFFF6F3FF);
const ink = Color(0xFF25213D);

const gradient = LinearGradient(
  colors: [purple, lavender, pink],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

final refreshData = ValueNotifier<int>(0);
final appTheme = ValueNotifier<ThemeMode>(ThemeMode.light);

void refreshAll() => refreshData.value++;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await OfflineSyncService.initialize(
    sendEvent: (event) async {
      return await ApiService.syncSessionEvent(event);
    },
  );

  runApp(const LiloApp());
}

int number(dynamic value) => value is num ? value.toInt() : 0;

String durationText(dynamic value) {
  final minutes = number(value);
  return '${minutes ~/ 60}h ${minutes % 60}min';
}

List<Map<String, dynamic>> maps(dynamic value) {
  if (value is! List) return [];
  return value.map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

void message(BuildContext context, Object text) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(text.toString().replaceFirst('Exception: ', '')),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

void changeTheme(String theme) {
  appTheme.value = theme == 'dark'
      ? ThemeMode.dark
      : theme == 'system'
      ? ThemeMode.system
      : ThemeMode.light;
}

Future<void> configureReminders(bool enabled) async {
  if (!NotificationService.supported) return;
  try {
    if (!enabled) {
      await NotificationService.cancelAll();
      return;
    }
    final allowed = await NotificationService.requestPermissions();
    if (!allowed) return;

    await NotificationService.dailyReminder();

    final stats = await ApiService.getDashboard();
    await NotificationService.cancel(NotificationService.streakReminderId);

    if (number(stats['todayMinutes']) < number(stats['dailyMinimumMinutes'])) {
      await NotificationService.streakReminder();
    }
  } catch (e) {
    debugPrint('Notifications: $e');
  }
}

// APPLICATION

class LiloApp extends StatelessWidget {
  const LiloApp({super.key});

  ThemeData theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: purple,
        brightness: brightness,
      ),
      scaffoldBackgroundColor: dark ? const Color(0xFF171426) : background,
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xFF302942) : const Color(0xFFF4F0FC),
        contentPadding: const EdgeInsets.all(17),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide.none,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: purple,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appTheme,
      builder: (context, mode, child) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Lolli Study',
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          themeMode: mode,
          home: const AuthGate(),
        );
      },
    );
  }
}

// COMPOSANTS DESIGN

class SoftCard extends StatelessWidget {
  final Widget child;
  final Color? color;
  final EdgeInsetsGeometry padding;

  const SoftCard({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(20),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.06),
            blurRadius: 22,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: child,
    );
  }
}

class GradientCard extends StatelessWidget {
  final Widget child;

  const GradientCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.23),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.white, fontSize: 15),
        child: child,
      ),
    );
  }
}

Widget heading(String title, [String? subtitle]) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 29,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.grey, fontSize: 14),
          ),
        ],
      ],
    ),
  );
}

Widget metric(IconData icon, String value, String label, Color color) {
  return SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(height: 14),
        Text(
          value,
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.grey)),
      ],
    ),
  );
}

Widget pageBody(List<Widget> children) {
  return Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: children,
      ),
    ),
  );
}

// AUTHENTIFICATION

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool loading = true;
  bool connected = false;

  @override
  void initState() {
    super.initState();
    check();
  }

  Future<void> check() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');

    if (!mounted) return;

    setState(() {
      connected = token != null && token.isNotEmpty;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return connected ? MainScreen(onLogout: check) : AuthPage(onSuccess: check);
  }
}

class AuthPage extends StatefulWidget {
  final VoidCallback onSuccess;

  const AuthPage({super.key, required this.onSuccess});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final form = GlobalKey<FormState>();

  final username = TextEditingController();
  final firstName = TextEditingController();
  final lastName = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final country = TextEditingController(text: 'Tunisie');

  bool register = false;
  bool busy = false;
  bool hidden = true;

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;

    setState(() => busy = true);

    try {
      if (register) {
        await ApiService.register(
          username.text,
          email.text,
          password.text,
          firstName: firstName.text,
          lastName: lastName.text,
          country: country.text,
        );
      }

      final result = await ApiService.login(email.text, password.text);

      final prefs = await SharedPreferences.getInstance();

      await prefs.setString('auth_token', result['token'] as String);

      await prefs.setString('active_user', email.text.trim().toLowerCase());

      final user = result['user'] as Map;

      changeTheme(user['theme']?.toString() ?? 'light');

      await configureReminders(user['notificationsEnabled'] == true);

      if (mounted) widget.onSuccess();
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(TextEditingController controller, String label, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        validator: (value) =>
            value == null || value.trim().isEmpty ? 'Champ obligatoire' : null,
      ),
    );
  }

  @override
  void dispose() {
    username.dispose();
    firstName.dispose();
    lastName.dispose();
    email.dispose();
    password.dispose();
    country.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: gradient),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(25),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(23),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Icon(
                        Icons.auto_stories_rounded,
                        color: Colors.white,
                        size: 52,
                      ),
                    ),
                    const SizedBox(height: 15),
                    const Text(
                      'Lolli Study',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Text(
                      'Focus. Grow. Achieve.',
                      style: TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 30),
                    SoftCard(
                      padding: const EdgeInsets.all(26),
                      child: Form(
                        key: form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            heading(
                              register ? 'Bienvenue !' : 'Bon retour !',
                              register
                                  ? 'Commence ton aventure.'
                                  : 'Prêt à atteindre tes objectifs ?',
                            ),
                            if (register) ...[
                              field(
                                username,
                                'Pseudonyme',
                                Icons.person_outline,
                              ),
                              field(firstName, 'Prénom', Icons.badge_outlined),
                              field(
                                lastName,
                                'Nom et prénom (nom de famille)',
                                Icons.badge_outlined,
                              ),
                              field(country, 'Pays', Icons.public),
                            ],
                            TextFormField(
                              controller: email,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                prefixIcon: Icon(Icons.mail_outline),
                              ),
                              validator: (v) => v == null || !v.contains('@')
                                  ? 'Email invalide'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: password,
                              obscureText: hidden,
                              decoration: InputDecoration(
                                labelText: 'Mot de passe',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  onPressed: () =>
                                      setState(() => hidden = !hidden),
                                  icon: Icon(
                                    hidden
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                  ),
                                ),
                              ),
                              validator: (v) => v == null || v.length < 6
                                  ? 'Minimum 6 caractères'
                                  : null,
                            ),
                            const SizedBox(height: 22),
                            FilledButton(
                              onPressed: busy ? null : submit,
                              child: busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      register ? "S'inscrire" : 'Se connecter',
                                    ),
                            ),
                            TextButton(
                              onPressed: busy
                                  ? null
                                  : () => setState(() => register = !register),
                              child: Text(
                                register
                                    ? 'Déjà un compte ? Connexion'
                                    : 'Créer un compte',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// NAVIGATION PRINCIPALE

class MainScreen extends StatefulWidget {
  final VoidCallback onLogout;

  const MainScreen({super.key, required this.onLogout});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.auto_stories_rounded, color: purple),
            SizedBox(width: 9),
            Text('Lolli Study', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsPage()),
            ),
          ),
          PopupMenuButton<int>(
            onSelected: (value) {
              if (value == 0) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HistoryPage()),
                );
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LeaderboardPage()),
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 0, child: Text('Historique')),
              PopupMenuItem(value: 1, child: Text('Classement & récompenses')),
            ],
          ),
        ],
      ),
      body: IndexedStack(
        index: index,
        children: [
          HomePage(onFocus: () => setState(() => index = 1)),
          const TimerPage(),
          const StatisticsPage(),
          const ChallengesPage(),
          ProfilePage(onLogout: widget.onLogout),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        height: 72,
        indicatorColor: lavender.withValues(alpha: 0.23),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (value) {
          setState(() => index = value);
          refreshAll();
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Accueil',
          ),
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            selectedIcon: Icon(Icons.timer_rounded),
            label: 'Focus',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_rounded),
            label: 'Stats',
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            label: 'Défis',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

// CHARGEMENT DES DONNEES

class ServerView extends StatefulWidget {
  final Future<dynamic> Function() load;
  final Widget Function(BuildContext, dynamic) builder;

  const ServerView({super.key, required this.load, required this.builder});

  @override
  State<ServerView> createState() => _ServerViewState();
}

class _ServerViewState extends State<ServerView> {
  late Future<dynamic> future;

  @override
  void initState() {
    super.initState();
    future = widget.load();
    refreshData.addListener(reload);
  }

  void reload() {
    if (mounted) {
      setState(() => future = widget.load());
    }
  }

  @override
  void dispose() {
    refreshData.removeListener(reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<dynamic>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.cloud_off, size: 45, color: lavender),
                  const SizedBox(height: 15),
                  Text('${snapshot.error}', textAlign: TextAlign.center),
                  const SizedBox(height: 15),
                  FilledButton(
                    onPressed: reload,
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(child: Text('Aucune donnée'));
        }

        return widget.builder(context, snapshot.data);
      },
    );
  }
}

// ACCUEIL

class HomePage extends StatelessWidget {
  final VoidCallback onFocus;

  const HomePage({super.key, required this.onFocus});

  @override
  Widget build(BuildContext context) {
    return ServerView(
      load: () => Future.wait([
        ApiService.getProfile(),
        ApiService.getDashboard(),
        ApiService.getChallenges(),
      ]),
      builder: (context, data) {
        final profile = data[0] as Map;
        final stats = data[1] as Map;
        final challenges = maps(data[2]);

        final today = number(stats['todayMinutes']);
        final goal = number(stats['dailyGoalMinutes']);
        final progress = goal > 0
            ? (today / goal).clamp(0.0, 1.0).toDouble()
            : 0.0;

        return pageBody([
          heading(
            'Hello, ${profile['username']} ✨',
            'Une nouvelle journée pour progresser.',
          ),
          GradientCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('TON OBJECTIF DU JOUR'),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            durationText(today),
                            style: const TextStyle(
                              fontSize: 31,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text('Objectif : ${durationText(goal)}'),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 80,
                      height: 80,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: progress,
                              strokeWidth: 8,
                              backgroundColor: Colors.white30,
                              color: Colors.white,
                              strokeCap: StrokeCap.round,
                            ),
                          ),
                          Text(
                            '${(progress * 100).round()}%',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: purple,
                  ),
                  onPressed: onFocus,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Commencer à étudier'),
                ),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: metric(
                  Icons.local_fire_department_rounded,
                  '${profile['currentStreak']} j',
                  'Streak',
                  Colors.deepOrange,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: metric(
                  Icons.bolt_rounded,
                  '${profile['totalXP']} XP',
                  'Expérience',
                  purple,
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: metric(
                  Icons.auto_awesome,
                  '${profile['level']}',
                  'Niveau',
                  lavender,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: metric(
                  Icons.check_circle_outline,
                  '${stats['totalSessions']}',
                  'Séances',
                  Colors.teal,
                ),
              ),
            ],
          ),
          heading('Mes challenges'),
          if (challenges.isEmpty)
            const SoftCard(child: Text('Aucun challenge pour le moment.')),
          ...challenges
              .take(3)
              .map(
                (c) => SoftCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.emoji_events_rounded,
                      color: purple,
                    ),
                    title: Text('${c['title']}'),
                    subtitle: Text('Objectif : ${c['targetMinutes']} min'),
                  ),
                ),
              ),
          const GradientCard(
            child: Row(
              children: [
                Icon(Icons.auto_awesome, color: Colors.white, size: 32),
                SizedBox(width: 15),
                Expanded(
                  child: Text(
                    'Les petits efforts quotidiens créent les grandes réussites.',
                  ),
                ),
              ],
            ),
          ),
        ]);
      },
    );
  }
}

// TIMER SECURISE PAR LE SERVEUR

class TimerPage extends StatefulWidget {
  const TimerPage({super.key});

  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> with WidgetsBindingObserver {
  final subject = TextEditingController();
  final target = TextEditingController(text: '25');

  String mode = 'Focus';
  bool useTarget = false;
  bool busy = false;
  bool synchronized = false;

  Map<String, dynamic>? session;
  Timer? ticker;
  final clock = Stopwatch();
  int baseElapsed = 0;
  bool? lastBreak;

  String? clientSessionId;
  int currentRevision = 0;

  static const String clientSessionKey = 'lollistudy_timer_client_session_id';

  Future<void> updateTimerNotifications() async {
    if (!NotificationService.supported) return;

    try {
      await NotificationService.cancelTimerNotifications();

      final profile = await ApiService.getProfile();

      if (!mounted ||
          profile['notificationsEnabled'] != true ||
          !running ||
          mode != 'Pomodoro') {
        return;
      }

      lastBreak = isBreak;

      if (isBreak) {
        await NotificationService.scheduleBreak(remaining);
      } else {
        await NotificationService.schedulePomodoro(remaining);
      }
    } catch (e) {
      debugPrint('Timer notifications: $e');
    }
  }

  bool get running => session?['status'] == 'Running';

  int get elapsed => baseElapsed + (running ? clock.elapsed.inSeconds : 0);

  int get studySeconds {
    if (mode == 'Pomodoro') {
      final cycles = elapsed ~/ 1800;
      final rest = elapsed % 1800;

      return cycles * 1500 + (rest > 1500 ? 1500 : rest);
    }

    final limit = number(session?['targetMinutes']) * 60;

    if (mode == 'Focus' && limit > 0 && elapsed > limit) {
      return limit;
    }

    return elapsed;
  }

  bool get isBreak => mode == 'Pomodoro' && elapsed % 1800 >= 1500;

  int get remaining {
    if (mode == 'Pomodoro') {
      final position = elapsed % 1800;
      return position < 1500 ? 1500 - position : 1800 - position;
    }

    final limit = number(session?['targetMinutes']) * 60;

    if (mode == 'Focus' && limit > 0) {
      return (limit - studySeconds).clamp(0, limit).toInt();
    }

    return elapsed;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    sync();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && running) {
        setState(() {});
        if (mode == 'Pomodoro' && lastBreak != isBreak) {
          lastBreak = isBreak;
          unawaited(updateTimerNotifications());
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy) {
      sync();
    }
  }

  Future<void> sync() async {
    if (busy) return;

    setState(() => busy = true);

    try {
      await OfflineSyncService.syncPending();
      await fetchActive();

      final pending = await OfflineSyncService.pendingCount();
      if (mounted && pending > 0) {
        message(context, '$pending événement(s) restent en attente.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => synchronized = false);
        message(context, e);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> fetchActive() async {
    final result = await ApiService.getActiveSession();
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      clock.stop();
      clock.reset();

      if (result['active'] == true) {
        session = Map<String, dynamic>.from(result['session'] as Map);

        mode = session!['mode'].toString();
        subject.text = session!['subject'].toString();
        baseElapsed = number(session!['elapsedSeconds']);
        currentRevision = number(session!['revision']);
        clientSessionId ??= prefs.getString(clientSessionKey);

        if (running) clock.start();
      } else {
        session = null;
        baseElapsed = 0;
        currentRevision = 0;
        clock.stop();
        clock.reset();
      }

      synchronized = true;
    });
    await updateTimerNotifications();
  }

  Future<void> action(String action) async {
    if (busy) return;

    int? targetMinutes;

    if (action == 'start') {
      if (subject.text.trim().isEmpty) {
        message(context, 'Choisis une matière.');
        return;
      }

      if (mode == 'Focus' && useTarget) {
        targetMinutes = int.tryParse(target.text);

        if (targetMinutes == null ||
            targetMinutes < 1 ||
            targetMinutes > 1440) {
          message(context, 'Objectif invalide.');
          return;
        }
      }
    }

    setState(() => busy = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now().toUtc();

      if (action == 'start') {
        clientSessionId = OfflineSyncService.generateClientSessionId();
        currentRevision = 0;

        await prefs.setString(clientSessionKey, clientSessionId!);

        baseElapsed = 0;
        clock
          ..stop()
          ..reset()
          ..start();

        setState(() {
          session = {
            'subject': subject.text.trim(),
            'mode': mode,
            'status': 'Running',
            'targetMinutes': targetMinutes,
            'elapsedSeconds': 0,
            'revision': 0,
          };
          synchronized = true;
        });

        await OfflineSyncService.enqueue(
          clientSessionId: clientSessionId!,
          action: 'start',
          occurredAt: now,
          expectedRevision: 0,
          subject: subject.text.trim(),
          mode: mode,
          targetMinutes: targetMinutes,
        );
      } else {
        clientSessionId ??= prefs.getString(clientSessionKey);

        if (clientSessionId == null) {
          throw Exception(
            'Identifiant de séance introuvable. '
            'Synchronise le timer ou commence une nouvelle séance.',
          );
        }

        if (session == null) {
          throw Exception('Aucune séance active.');
        }

        if (action == 'pause') {
          baseElapsed = elapsed;
          clock
            ..stop()
            ..reset();
        } else if (action == 'resume') {
          clock
            ..stop()
            ..reset()
            ..start();
        }

        await OfflineSyncService.enqueue(
          clientSessionId: clientSessionId!,
          action: action,
          occurredAt: now,
          expectedRevision: currentRevision,
          activeStudySessionId: number(session?['id']) == 0
              ? null
              : number(session?['id']),
        );

        if (action == 'pause') {
          setState(() {
            session!['status'] = 'Paused';
          });
        } else if (action == 'resume') {
          setState(() {
            session!['status'] = 'Running';
          });
        } else if (action == 'stop') {
          setState(() {
            session = null;
            baseElapsed = 0;
            currentRevision = 0;
            clock
              ..stop()
              ..reset();
          });

          await prefs.remove(clientSessionKey);
          clientSessionId = null;
          refreshAll();
        } else {
          throw ArgumentError('Action inconnue: $action');
        }
      }

      final pending = await OfflineSyncService.pendingCount();

      if (mounted) {
        if (pending > 0) {
          message(
            context,
            '$pending événement(s) en attente de synchronisation.',
          );
        } else if (action == 'stop') {
          message(context, 'Séance terminée et synchronisée.');
        }
      }

      if (action == 'stop' && pending == 0) {
        await fetchActive();
        refreshAll();
        try {
          final profile = await ApiService.getProfile();
          await configureReminders(profile['notificationsEnabled'] == true);
        } catch (e) {
          debugPrint('Reminders: $e');
        }
      }
    } catch (e) {
      if (mounted) {
        message(context, 'Synchronisation en attente : $e');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String format(int seconds) {
    final h = seconds ~/ 3600;
    final m = ((seconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');

    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker?.cancel();
    clock.stop();
    subject.dispose();
    target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = session != null;

    final shown = !active && mode == 'Pomodoro' ? 1500 : remaining;

    final limit = number(session?['targetMinutes']) * 60;

    final progress = mode == 'Pomodoro'
        ? (1 - shown / (isBreak ? 300 : 1500)).clamp(0.0, 1.0).toDouble()
        : limit > 0
        ? (studySeconds / limit).clamp(0.0, 1.0).toDouble()
        : (elapsed % 3600) / 3600;

    return pageBody([
      heading('Focus Space', 'Un moment rien que pour toi.'),
      Wrap(
        spacing: 8,
        children: ['Focus', 'Pomodoro', 'Stopwatch']
            .map(
              (item) => ChoiceChip(
                label: Text(item),
                selected: mode == item,
                onSelected: active || busy
                    ? null
                    : (_) => setState(() => mode = item),
              ),
            )
            .toList(),
      ),
      const SizedBox(height: 20),
      SoftCard(
        child: Column(
          children: [
            const SizedBox(height: 15),
            Text(
              isBreak ? 'Pause bien méritée' : 'Stay focused',
              style: const TextStyle(
                color: purple,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 245,
              height: 245,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [
                          lavender.withValues(alpha: 0.12),
                          pink.withValues(alpha: 0.12),
                        ],
                      ),
                    ),
                  ),
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 10,
                      strokeCap: StrokeCap.round,
                      color: isBreak ? Colors.teal : lavender,
                      backgroundColor: lavender.withValues(alpha: 0.17),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isBreak
                            ? Icons.coffee_rounded
                            : Icons.auto_stories_rounded,
                        color: purple,
                        size: 34,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        format(shown),
                        style: const TextStyle(
                          fontSize: 43,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        !active
                            ? 'Prêt à commencer'
                            : running
                            ? 'En cours'
                            : 'En pause',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),
            if (mode == 'Pomodoro')
              Text(
                '25 min focus • 5 min pause\n'
                '${studySeconds ~/ 1500} Pomodoro(s)',
                textAlign: TextAlign.center,
              ),
            if (active) Text('Temps étudié : ${format(studySeconds)}'),
            const SizedBox(height: 20),
          ],
        ),
      ),
      TextField(
        controller: subject,
        enabled: !active && !busy,
        maxLength: 100,
        decoration: const InputDecoration(
          labelText: 'Matière / Tâche',
          prefixIcon: Icon(Icons.menu_book_outlined),
        ),
      ),
      if (mode == 'Focus' && !active) ...[
        SwitchListTile(
          title: const Text('Définir un objectif'),
          value: useTarget,
          onChanged: busy ? null : (value) => setState(() => useTarget = value),
        ),
        if (useTarget)
          TextField(
            controller: target,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Objectif en minutes'),
          ),
      ],
      const SizedBox(height: 18),
      if (!synchronized)
        FilledButton.icon(
          onPressed: busy ? null : sync,
          icon: const Icon(Icons.sync),
          label: const Text('Synchroniser'),
        ),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: busy
                  ? null
                  : () => action(
                      !active
                          ? 'start'
                          : running
                          ? 'pause'
                          : 'resume',
                    ),
              icon: Icon(running ? Icons.pause : Icons.play_arrow),
              label: Text(
                busy
                    ? 'Patiente...'
                    : !active
                    ? 'Commencer'
                    : running
                    ? 'Pause'
                    : 'Reprendre',
              ),
            ),
          ),
          if (active) ...[
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: busy ? null : () => action('stop'),
              icon: const Icon(Icons.stop_rounded),
              label: const Text('Terminer'),
            ),
          ],
        ],
      ),
      const SizedBox(height: 12),
      Text(
        synchronized
            ? 'Timer synchronisé avec le serveur'
            : 'Synchronisation nécessaire',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.grey),
      ),
    ]);
  }
}

// STATISTIQUES

class StatisticsPage extends StatelessWidget {
  const StatisticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ServerView(
      load: ApiService.getDashboard,
      builder: (context, data) {
        final stats = data as Map;
        final weekly = maps(stats['weekly']);
        final subjects = maps(stats['subjects']);
        final heatmap = maps(stats['heatmap']);
        final daily = maps(stats['daily']);

        int maximum = 1;

        for (final day in weekly) {
          final minutes = number(day['totalMinutes']);
          if (minutes > maximum) maximum = minutes;
        }

        final total = number(stats['totalMinutes']);

        return pageBody([
          heading('Tes statistiques', 'Visualise chaque progrès.'),
          GradientCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('TEMPS TOTAL D’ÉTUDE'),
                const SizedBox(height: 10),
                Text(
                  durationText(total),
                  style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text('${stats['totalSessions']} séances terminées'),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: metric(
                  Icons.calendar_view_week,
                  durationText(stats['weeklyMinutes']),
                  'Cette semaine',
                  purple,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: metric(
                  Icons.calendar_month,
                  durationText(stats['monthlyMinutes']),
                  'Ce mois',
                  lavender,
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: metric(
                  Icons.timer_outlined,
                  '${stats['averageMinutes']} min',
                  'Moyenne',
                  Colors.teal,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: metric(
                  Icons.local_fire_department,
                  '${stats['bestStreak']} j',
                  'Record streak',
                  Colors.deepOrange,
                ),
              ),
            ],
          ),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Activité hebdomadaire'),
                SizedBox(
                  height: 185,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List.generate(weekly.length, (i) {
                      final minutes = number(weekly[i]['totalMinutes']);

                      return Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text('$minutes'),
                              const SizedBox(height: 5),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 500),
                                height: 5 + 125 * minutes / maximum,
                                decoration: BoxDecoration(
                                  gradient: gradient,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                i < 7
                                    ? ['L', 'M', 'M', 'J', 'V', 'S', 'D'][i]
                                    : '',
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Progression quotidienne'),
                if (daily.isEmpty) const Text('Aucune activité.'),
                ...daily.reversed
                    .take(7)
                    .map(
                      (day) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${day['date'] ?? day['day'] ?? ''}'),
                        trailing: Text('${day['totalMinutes']} min'),
                      ),
                    ),
              ],
            ),
          ),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Mes matières'),
                if (subjects.isEmpty) const Text('Aucune matière étudiée.'),
                ...subjects.map((item) {
                  final minutes = number(item['totalMinutes']);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 17),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text('${item['subject']}')),
                            Text('$minutes min'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: total > 0
                              ? (minutes / total).clamp(0.0, 1.0).toDouble()
                              : 0,
                          minHeight: 9,
                          borderRadius: BorderRadius.circular(10),
                          color: lavender,
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading('Heatmap', 'Activité des 365 derniers jours'),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: heatmap.map((day) {
                    final minutes = number(day['totalMinutes']);

                    return Tooltip(
                      message: '${day['date'] ?? day['day']}: $minutes min',
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: minutes == 0
                              ? lavender.withValues(alpha: 0.12)
                              : purple.withValues(
                                  alpha: (minutes / 120)
                                      .clamp(0.25, 1.0)
                                      .toDouble(),
                                ),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ]);
      },
    );
  }
}

// HISTORIQUE

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historique')),
      body: ServerView(
        load: ApiService.getSessions,
        builder: (context, data) {
          final sessions = maps(data);

          return pageBody([
            heading('Mes séances', 'Chaque minute compte.'),
            if (sessions.isEmpty) const SoftCard(child: Text('Aucune séance.')),
            ...sessions.map((session) {
              final date = DateTime.tryParse('${session['createdAt']}')
                  ?.toLocal();

              return SoftCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFECE3FF),
                    child: Icon(Icons.menu_book, color: purple),
                  ),
                  title: Text('${session['subject']}'),
                  subtitle: Text(
                    '${session['durationMinutes']} min • '
                    '${date == null ? '' : '${date.day}/${date.month}/${date.year}'}',
                  ),
                  trailing: Text(
                    '+${session['xp']} XP',
                    style: const TextStyle(
                      color: purple,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
            }),
          ]);
        },
      ),
    );
  }
}

// CHALLENGES

class ChallengesPage extends StatefulWidget {
  const ChallengesPage({super.key});

  @override
  State<ChallengesPage> createState() => _ChallengesPageState();
}

class _ChallengesPageState extends State<ChallengesPage> {
  Future<void> createChallenge() async {
    final title = TextEditingController();
    final minutes = TextEditingController(text: '60');
    final days = TextEditingController(text: '7');
    final minimum = TextEditingController(text: '30');

    String type = 'TimeGoal';
    bool collective = false;

    DateTime endDate = DateTime.now().add(const Duration(days: 8));

    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Nouveau challenge'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Titre'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: type,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                      value: 'TimeGoal',
                      child: Text('Time Goal'),
                    ),
                    DropdownMenuItem(
                      value: 'SpeedRace',
                      child: Text('Speed Race'),
                    ),
                    DropdownMenuItem(
                      value: 'RankingBattle',
                      child: Text('Ranking Battle'),
                    ),
                    DropdownMenuItem(
                      value: 'StreakChallenge',
                      child: Text('Streak Challenge'),
                    ),
                  ],
                  onChanged: (value) {
                    update(() => type = value!);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: minutes,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Objectif (minutes)',
                  ),
                ),
                if (type == 'StreakChallenge') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: days,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de jours',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: minimum,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Minimum quotidien',
                    ),
                  ),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Challenge collectif'),
                  value: collective,
                  onChanged: (value) {
                    update(() => collective = value);
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    'Fin : ${endDate.day}/${endDate.month}/${endDate.year}',
                  ),
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: endDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );

                    if (date != null) {
                      update(() {
                        endDate = DateTime(
                          date.year,
                          date.month,
                          date.day,
                          23,
                          59,
                        );
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );

    try {
      if (accepted == true) {
        final goal = int.tryParse(minutes.text);
        final required = int.tryParse(days.text);
        final daily = int.tryParse(minimum.text);

        if (title.text.trim().isEmpty ||
            goal == null ||
            goal < 1 ||
            required == null ||
            required < 1 ||
            daily == null ||
            daily < 1) {
          throw Exception('Vérifie les valeurs saisies.');
        }

        await ApiService.addChallenge(
          title.text,
          goal,
          type: type,
          isCollective: collective,
          startDate: DateTime.now(),
          endDate: endDate,
          registrationDeadline: endDate,
          requiredDays: required,
          dailyMinimumMinutes: daily,
        );

        refreshAll();

        if (mounted) message(context, 'Challenge créé !');
      }
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      title.dispose();
      minutes.dispose();
      days.dispose();
      minimum.dispose();
    }
  }

  Future<String?> ask(String title, String label) async {
    final controller = TextEditingController();

    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Valider'),
          ),
        ],
      ),
    );

    controller.dispose();
    return value;
  }

  Future<void> join() async {
    final code = await ask('Rejoindre un défi', 'Code du challenge');

    if (code == null || code.isEmpty) return;

    try {
      await ApiService.joinChallengeByCode(code);
      refreshAll();

      if (mounted) message(context, 'Challenge rejoint !');
    } catch (e) {
      if (mounted) message(context, e);
    }
  }

  Future<void> invite(int id) async {
    final email = await ask('Inviter un étudiant', 'Email');

    if (email == null || email.isEmpty) return;

    try {
      await ApiService.inviteUser(id, email);

      if (mounted) message(context, 'Invitation envoyée !');
    } catch (e) {
      if (mounted) message(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ServerView(
      load: ApiService.getChallenges,
      builder: (context, data) {
        final challenges = maps(data);

        return pageBody([
          heading('Challenges', 'Dépasse tes limites, à ton rythme.'),
          GradientCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  color: Colors.white,
                  size: 45,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Ready for a challenge?',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: purple,
                  ),
                  onPressed: createChallenge,
                  icon: const Icon(Icons.add),
                  label: const Text('Créer un challenge'),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: join,
                icon: const Icon(Icons.group_add),
                label: const Text('Rejoindre'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const InvitationsPage()),
                ),
                icon: const Icon(Icons.mail_outline),
                label: const Text('Invitations'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          heading('Mes défis'),
          if (challenges.isEmpty)
            const SoftCard(child: Text('Aucun challenge.')),
          ...challenges.map((challenge) {
            final id = number(challenge['id']);
            final collective = challenge['isCollective'] == true;

            return SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: lavender.withValues(alpha: 0.2),
                        child: Icon(
                          collective ? Icons.groups : Icons.flag,
                          color: purple,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${challenge['title']}',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${challenge['type']} • '
                    '${collective ? 'Collectif' : 'Personnel'}',
                  ),
                  const SizedBox(height: 8),
                  Text('Objectif : ${challenge['targetMinutes']} min'),
                  if (challenge['type'] == 'StreakChallenge')
                    Text(
                      '${challenge['requiredDays']} jours • '
                      '${challenge['dailyMinimumMinutes']} min/jour',
                    ),
                  if (collective && challenge['joinCode'] != null) ...[
                    const SizedBox(height: 12),
                    const Text('Code de participation :'),
                    SelectableText(
                      '${challenge['joinCode']}',
                      style: const TextStyle(color: purple),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                ChallengeRankingPage(challenge: challenge),
                          ),
                        ),
                        icon: const Icon(Icons.leaderboard),
                        label: const Text('Progression'),
                      ),
                      if (collective)
                        TextButton.icon(
                          onPressed: () => invite(id),
                          icon: const Icon(Icons.person_add),
                          label: const Text('Inviter'),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ]);
      },
    );
  }
}

class ChallengeRankingPage extends StatelessWidget {
  final Map<String, dynamic> challenge;

  const ChallengeRankingPage({super.key, required this.challenge});

  @override
  Widget build(BuildContext context) {
    final id = number(challenge['id']);

    return Scaffold(
      appBar: AppBar(title: const Text('Progression du défi')),
      body: ServerView(
        load: () => ApiService.getChallengeRanking(id),
        builder: (context, data) {
          final ranking = maps(data);

          return pageBody([
            heading('${challenge['title']}'),
            ...ranking.map((user) {
              final streak = challenge['type'] == 'StreakChallenge';

              final target = number(
                streak ? challenge['requiredDays'] : challenge['targetMinutes'],
              );

              final progress = number(
                streak ? user['streakDays'] : user['totalMinutes'],
              );

              return SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(child: Text('${user['rank']}')),
                      title: Text('${user['username']}'),
                      subtitle: Text(
                        user['isCurrentUser'] == true ? 'Moi' : 'Participant',
                      ),
                      trailing: Text(
                        user['completed'] == true
                            ? '🏆 Terminé'
                            : '$progress ${streak ? 'j' : 'min'}',
                      ),
                    ),
                    LinearProgressIndicator(
                      value: target > 0
                          ? (progress / target).clamp(0.0, 1.0).toDouble()
                          : 0,
                      minHeight: 9,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ],
                ),
              );
            }),
          ]);
        },
      ),
    );
  }
}

// INVITATIONS

class InvitationsPage extends StatelessWidget {
  const InvitationsPage({super.key});

  Future<void> respond(BuildContext context, int id, bool accept) async {
    try {
      await ApiService.respondInvitation(id, accept);
      refreshAll();

      if (context.mounted) {
        message(
          context,
          accept ? 'Invitation acceptée !' : 'Invitation refusée.',
        );
      }
    } catch (e) {
      if (context.mounted) message(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Invitations')),
      body: ServerView(
        load: ApiService.getInvitations,
        builder: (context, data) {
          final invitations = maps(data);

          return pageBody([
            heading('Mes invitations'),
            if (invitations.isEmpty)
              const SoftCard(child: Text('Aucune invitation.')),
            ...invitations.map(
              (invitation) => SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${invitation['challengeTitle']}',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('De : ${invitation['sender']}'),
                    Text('Statut : ${invitation['status']}'),
                    if (invitation['status'] == 'Pending') ...[
                      const SizedBox(height: 15),
                      Wrap(
                        spacing: 10,
                        children: [
                          FilledButton(
                            onPressed: () => respond(
                              context,
                              number(invitation['id']),
                              true,
                            ),
                            child: const Text('Accepter'),
                          ),
                          OutlinedButton(
                            onPressed: () => respond(
                              context,
                              number(invitation['id']),
                              false,
                            ),
                            child: const Text('Refuser'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

// CLASSEMENT ET RECOMPENSES

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  String period = 'general';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Classement')),
      body: ServerView(
        key: ValueKey(period),
        load: () => Future.wait([
          ApiService.getLeaderboard(period: period),
          ApiService.getProfile(),
        ]),
        builder: (context, data) {
          final ranking = maps(data[0]);
          final profile = data[1] as Map;
          final badges = List<String>.from(profile['badges'] ?? []);

          return pageBody([
            heading('Leaderboard', 'Progresse avec la communauté.'),
            Wrap(
              spacing: 8,
              children: [
                for (final entry in {
                  'general': 'Global',
                  'weekly': 'Semaine',
                  'monthly': 'Mois',
                }.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: period == entry.key,
                    onSelected: (_) {
                      setState(() => period = entry.key);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 20),
            ...ranking.map((user) {
              final rank = user['rank'];

              return SoftCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: rank == 1
                        ? Colors.amber.shade100
                        : lavender.withValues(alpha: 0.2),
                    child: Text(rank == 1 ? '🏆' : '${rank ?? '—'}'),
                  ),
                  title: Text(
                    '${user['username']}'
                    '${user['isCurrentUser'] == true ? ' (Moi)' : ''}',
                  ),
                  subtitle: Text(
                    rank == null
                        ? 'Profil privé'
                        : '${user['totalMinutes']} min • Niveau ${user['level']}',
                  ),
                  trailing: Text(
                    '${user['totalXP']} XP',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: purple,
                    ),
                  ),
                ),
              );
            }),
            heading('Mes récompenses'),
            GradientCard(
              child: Column(
                children: [
                  const Icon(Icons.auto_awesome, color: Colors.white, size: 45),
                  const SizedBox(height: 12),
                  Text(
                    'Niveau ${profile['level']}',
                    style: const TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text('${profile['totalXP']} XP'),
                  Text('${profile['currentStreak']} jours de streak'),
                ],
              ),
            ),
            heading('Mes badges'),
            if (badges.isEmpty)
              const SoftCard(
                child: Text('Étudie pour débloquer ton premier badge.'),
              ),
            ...badges.map(
              (badge) => SoftCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.workspace_premium,
                    color: purple,
                    size: 35,
                  ),
                  title: Text(badge),
                  subtitle: const Text('Badge débloqué'),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

// NOTIFICATIONS

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Tout marquer comme lu',
            icon: const Icon(Icons.done_all),
            onPressed: () async {
              try {
                await ApiService.markAllNotificationsRead();
                refreshAll();
              } catch (e) {
                if (context.mounted) message(context, e);
              }
            },
          ),
        ],
      ),
      body: ServerView(
        load: ApiService.getNotifications,
        builder: (context, data) {
          final notifications = maps(data);

          return pageBody([
            heading('Quoi de neuf ?'),
            if (notifications.isEmpty)
              const SoftCard(child: Text('Aucune notification.')),
            ...notifications.map(
              (notification) => SoftCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    notification['isRead'] == true
                        ? Icons.notifications_none
                        : Icons.notifications_active,
                    color: purple,
                  ),
                  title: Text(
                    '${notification['title']}',
                    style: TextStyle(
                      fontWeight: notification['isRead'] == true
                          ? FontWeight.normal
                          : FontWeight.bold,
                    ),
                  ),
                  subtitle: Text('${notification['message']}'),
                  onTap: () async {
                    try {
                      await ApiService.markNotificationRead(
                        number(notification['id']),
                      );
                      refreshAll();
                    } catch (e) {
                      if (context.mounted) message(context, e);
                    }
                  },
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

// PROFIL

class ProfilePage extends StatefulWidget {
  final VoidCallback onLogout;

  const ProfilePage({super.key, required this.onLogout});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool busy = false;

  Future<void> save(
    Map profile, {
    String? username,
    String? country,
    String? firstName,
    String? lastName,
    int? dailyGoalMinutes,
    String? theme,
    bool? notificationsEnabled,
    bool? isProfilePublic,
    bool? isStatisticsPublic,
    bool? isActivityPublic,
  }) async {
    if (busy) return;

    setState(() => busy = true);

    try {
      await ApiService.updateProfile(
        username ?? '${profile['username']}',
        country ?? '${profile['country']}',
        firstName: firstName,
        lastName: lastName,
        dailyGoalMinutes: dailyGoalMinutes,
        theme: theme,
        notificationsEnabled: notificationsEnabled,
        isProfilePublic: isProfilePublic,
        isStatisticsPublic: isStatisticsPublic,
        isActivityPublic: isActivityPublic,
      );

      if (theme != null) changeTheme(theme);

      if (notificationsEnabled != null) {
        await configureReminders(notificationsEnabled);
        refreshAll();
      }

      refreshAll();

      if (mounted) message(context, 'Profil enregistré.');
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit(Map profile) async {
    final name = TextEditingController(text: '${profile['username']}');

    final first = TextEditingController(text: '${profile['firstName'] ?? ''}');

    final last = TextEditingController(text: '${profile['lastName'] ?? ''}');

    final country = TextEditingController(text: '${profile['country']}');

    final goal = TextEditingController(text: '${profile['dailyGoalMinutes']}');

    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Modifier mon profil'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in {
                'Pseudonyme': name,
                'Prénom': first,
                'Nom': last,
                'Pays': country,
                'Objectif quotidien (min)': goal,
              }.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    controller: entry.value,
                    decoration: InputDecoration(labelText: entry.key),
                    keyboardType: entry.value == goal
                        ? TextInputType.number
                        : TextInputType.text,
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );

    if (accepted == true) {
      final minutes = int.tryParse(goal.text);

      if (minutes == null || minutes < 1 || minutes > 1440) {
        if (mounted) message(context, 'Objectif invalide.');
      } else {
        await save(
          profile,
          username: name.text,
          country: country.text,
          firstName: first.text,
          lastName: last.text,
          dailyGoalMinutes: minutes,
        );
      }
    }

    name.dispose();
    first.dispose();
    last.dispose();
    country.dispose();
    goal.dispose();
  }

  Future<void> uploadPhoto() async {
    if (busy) return;

    setState(() => busy = true);

    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1000,
        imageQuality: 80,
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();

      if (bytes.length > 2 * 1024 * 1024) {
        throw Exception('Photo trop volumineuse (maximum 2 Mo).');
      }

      await ApiService.uploadProfilePhoto(bytes, image.name);

      refreshAll();
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> deleteAccount() async {
    final password = TextEditingController();

    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer mon compte ?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Cette action est définitive. Tes données seront supprimées.',
            ),
            const SizedBox(height: 15),
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirmer le mot de passe',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );

    try {
      if (accepted == true) {
        await ApiService.deleteAccount(password.text);
        try {
          await NotificationService.cancelAll();
        } catch (e) {
          debugPrint('Notifications: $e');
        }

        if (mounted) widget.onLogout();
      }
    } catch (e) {
      if (mounted) message(context, e);
    } finally {
      password.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ServerView(
      load: () async {
        final profile = await ApiService.getProfile();
        final photo = await ApiService.getProfilePhoto();

        return {'profile': profile, 'photo': photo};
      },
      builder: (context, data) {
        final profile = data['profile'] as Map;
        final photo = data['photo'] as List<int>?;

        return pageBody([
          heading('Mon profil', 'Ton espace personnel.'),
          GradientCard(
            child: Column(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 48,
                      backgroundColor: Colors.white,
                      backgroundImage: photo == null
                          ? null
                          : MemoryImage(Uint8List.fromList(photo)),
                      child: photo == null
                          ? const Icon(Icons.person, color: purple, size: 48)
                          : null,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: GestureDetector(
                        onTap: busy ? null : uploadPhoto,
                        child: const CircleAvatar(
                          radius: 17,
                          backgroundColor: purple,
                          child: Icon(
                            Icons.camera_alt,
                            size: 17,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                Text(
                  '${profile['username']}',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text('${profile['email']}'),
                const SizedBox(height: 10),
                Text('Niveau ${profile['level']} • ${profile['totalXP']} XP'),
              ],
            ),
          ),
          SoftCard(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Nom complet'),
                  subtitle: Text(
                    '${profile['firstName'] ?? ''} '
                    '${profile['lastName'] ?? ''}',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.public),
                  title: const Text('Pays'),
                  subtitle: Text('${profile['country']}'),
                ),
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: const Text('Objectif quotidien'),
                  subtitle: Text(durationText(profile['dailyGoalMinutes'])),
                ),
                FilledButton.icon(
                  onPressed: busy ? null : () => edit(profile),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Modifier le profil'),
                ),
                if (photo != null)
                  TextButton(
                    onPressed: busy
                        ? null
                        : () async {
                            try {
                              await ApiService.deleteProfilePhoto();
                              refreshAll();
                            } catch (e) {
                              if (context.mounted) message(context, e);
                            }
                          },
                    child: const Text('Supprimer la photo'),
                  ),
              ],
            ),
          ),
          heading('Préférences'),
          SoftCard(
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  initialValue: profile['theme'] ?? 'light',
                  decoration: const InputDecoration(
                    labelText: 'Apparence',
                    prefixIcon: Icon(Icons.palette_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'light', child: Text('Mode clair')),
                    DropdownMenuItem(value: 'dark', child: Text('Mode sombre')),
                    DropdownMenuItem(value: 'system', child: Text('Système')),
                  ],
                  onChanged: busy
                      ? null
                      : (value) => save(profile, theme: value),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  title: const Text('Notifications'),
                  value: profile['notificationsEnabled'] == true,
                  onChanged: busy
                      ? null
                      : (value) => save(profile, notificationsEnabled: value),
                ),
              ],
            ),
          ),
          heading('Confidentialité'),
          SoftCard(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Profil public'),
                  value: profile['isProfilePublic'] == true,
                  onChanged: busy
                      ? null
                      : (value) => save(profile, isProfilePublic: value),
                ),
                SwitchListTile(
                  title: const Text('Statistiques publiques'),
                  subtitle: const Text(
                    'Avec un profil public, permet le classement.',
                  ),
                  value: profile['isStatisticsPublic'] == true,
                  onChanged: busy
                      ? null
                      : (value) => save(profile, isStatisticsPublic: value),
                ),
                SwitchListTile(
                  title: const Text('Activité publique'),
                  value: profile['isActivityPublic'] == true,
                  onChanged: busy
                      ? null
                      : (value) => save(profile, isActivityPublic: value),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () async {
                    try {
                      await NotificationService.cancelAll();
                    } catch (e) {
                      debugPrint('Notifications: $e');
                    }
                    await ApiService.logout();
                    changeTheme('light');

                    if (mounted) widget.onLogout();
                  },
            icon: const Icon(Icons.logout),
            label: const Text('Déconnexion'),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: busy ? null : deleteAccount,
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            label: const Text(
              'Supprimer mon compte',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ]);
      },
    );
  }
}

