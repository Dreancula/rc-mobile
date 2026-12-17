import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/database/hive_db.dart';
import 'core/services/local_notification_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/supabase_service.dart';
import 'core/theme/app_theme.dart';
import 'core/localization/language_provider.dart';
import 'features/home/data/repositories/cart_repository.dart';
import 'features/home/data/repositories/order_repository.dart';
import 'features/splash/presentation/screens/splash_screen.dart';
import 'features/auth/presentation/screens/auth_screen.dart';
import 'features/main_navigation/presentation/screens/main_navigation_screen.dart';
import 'features/admin/presentation/screens/admin_screen.dart';
import 'features/home/presentation/screens/history_screen.dart';
import 'features/home/presentation/screens/chat_screen.dart';
import 'features/notifications/presentation/screens/notification_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SupabaseService.init();
  await HiveDb.instance.init();
  NotificationService().initialize();

  // Sync Supabase & Hive in background
  SupabaseService.syncWithHive();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ),
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ChangeNotifierProvider.value(value: NotificationService()),
      ],
      child: const RepublikCasualApp(),
    ),
  );
}

class RepublikCasualApp extends StatefulWidget {
  const RepublikCasualApp({super.key});

  @override
  State<RepublikCasualApp> createState() => _RepublikCasualAppState();
}

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

class _RepublikCasualAppState extends State<RepublikCasualApp> {
  bool _isInitialized = false;
  Widget _currentScreen = const SizedBox.shrink();

  @override
  void initState() {
    super.initState();
    _initializeApp();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      LocalNotificationService.instance.setTapHandler(_handleNotificationTap);
    });
  }

  void _handleNotificationTap(Map<String, dynamic> payload) {
    final nav = appNavigatorKey.currentState;
    if (nav == null) return;
    final session = HiveDb.instance.getUserSession();
    final role = session?['role']?.toString() ?? 'user';
    final route = (payload['route'] ?? '').toString();

    if (route == 'chat') {
      if (role == 'admin') {
        nav.push(MaterialPageRoute(builder: (_) => AdminScreen(initialIndex: 8, onLogout: _navigateToAuth)));
      } else {
        nav.push(MaterialPageRoute(builder: (_) => const ChatScreen()));
      }
      return;
    }

    if (route == 'order') {
      if (role == 'admin') {
        nav.push(MaterialPageRoute(builder: (_) => AdminScreen(initialIndex: 3, onLogout: _navigateToAuth)));
      } else {
        nav.push(MaterialPageRoute(builder: (_) => const HistoryScreen()));
      }
      return;
    }

    // Fallback
    nav.push(MaterialPageRoute(
      builder: (_) => NotificationScreen(recipient: role == 'admin' ? 'admin' : 'user'),
    ));
  }

  void _initializeApp() {
    final session = HiveDb.instance.getUserSession();
    final hasSession = session != null;
    final role = session?['role'] ?? 'user';

    setState(() {
      _currentScreen = SplashScreen(
        onSplashComplete: hasSession
            ? role == 'admin'
                ? () => _navigateToAdmin()
                : () => _navigateToMain()
            : () => _navigateToAuth(),
      );
      _isInitialized = true;
    });
  }

  void _navigateToAuth() {
    setState(() {
      _currentScreen = AuthScreen(
        onAuthSuccess: _onAuthSuccess,
      );
    });
  }

  Future<void> _postLoginSync() async {
    // Reload singletons so they don't carry previous account state.
    CartRepository().reload();
    OrderRepository().reload();
    NotificationService().initialize();
    try {
      await SupabaseService.syncAllForActiveSession();
      CartRepository().reload();
      OrderRepository().reload();
      await NotificationService().refresh();
    } catch (_) {}
  }

  void _onAuthSuccess() {
    final session = HiveDb.instance.getUserSession();
    final role = session?['role'] ?? 'user';
    // Fire-and-forget sync after login.
    _postLoginSync();

    setState(() {
      _currentScreen = role == 'admin'
          ? AdminScreen(onLogout: _navigateToAuth)
          : MainNavigationScreen(onLogout: _navigateToAuth);
    });
  }

  void _navigateToMain() {
    _postLoginSync();
    setState(() {
      _currentScreen = MainNavigationScreen(onLogout: _navigateToAuth);
    });
  }

  void _navigateToAdmin() {
    _postLoginSync();
    setState(() {
      _currentScreen = AdminScreen(onLogout: _navigateToAuth);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, langProvider, _) {
        return MaterialApp(
          navigatorKey: appNavigatorKey,
          title: 'Republik Casual',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          locale: langProvider.flutterLocale,
          supportedLocales: const [
            Locale('en'),
            Locale('id'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: _isInitialized ? _currentScreen : _buildLoadingScreen(),
        );
      },
    );
  }

  Widget _buildLoadingScreen() {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
}
