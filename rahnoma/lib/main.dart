// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'; 
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:app_links/app_links.dart'; 
import 'package:cloud_firestore/cloud_firestore.dart'; 
import 'services/currency_service.dart';

import 'firebase_options.dart';
import '/i18n/app_localizations.dart'; 

// --- SCREEN, MODEL & SERVICE IMPORTS ---
import 'models/property.dart';
import 'services/update_service.dart'; 
import 'screens/property_detail_screen.dart';
import 'screens/language_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/verify_email_screen.dart';
import 'screens/create_property_screen.dart';
import 'screens/favorites_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/my_posts_screen.dart';
import 'screens/about_us_screen.dart';

// --- GLOBAL NAVIGATOR KEY ---
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

const fbBlue = Color(0xFF1877F2);
const fbBlueDark = Color(0xFF166FE5);
const fbBlueLight = Color(0xFFE7F3FF);
const fbGreen = Color(0xFF42B72A);

const fbText = Color(0xFF050505);
const fbGray = Color(0xFF65676B);
const fbBg = Color(0xFFF0F2F5);

ThemeData fbLightTheme() {
  final scheme = const ColorScheme.light(
    primary: fbBlue,
    onPrimary: Colors.white,
    secondary: fbGreen,
    onSecondary: Colors.white,
    surface: Colors.white,
    onSurface: fbText,
    background: fbBg,
    onBackground: fbText,
    error: Colors.red,
    onError: Colors.white,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: fbBg,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: fbText,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: fbBlue,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: fbBlue,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: fbBlue,
        side: const BorderSide(color: fbBlue),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: fbBlue),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: const TextStyle(color: fbGray),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: fbGray.withOpacity(.25)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: fbGray.withOpacity(.25)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: fbBlue, width: 1.5),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: fbBlue,
      unselectedLabelColor: fbGray,
      indicatorSize: TabBarIndicatorSize.label,
      indicator: const UnderlineTabIndicator(
        borderSide: BorderSide(color: fbBlue, width: 2),
      ),
    ),
    chipTheme: ChipThemeData(
      side: BorderSide.none,
      backgroundColor: fbBlueLight,
      labelStyle: const TextStyle(color: fbBlue, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: fbBlue,
      foregroundColor: Colors.white,
    ),
    sliderTheme: const SliderThemeData(
      trackHeight: 8,
      activeTrackColor: fbBlue,
      inactiveTrackColor: Color(0x331877F2),
      thumbColor: fbBlue,
      overlayColor: Color(0x141877F2),
      valueIndicatorColor: fbBlue,
      showValueIndicator: ShowValueIndicator.always,
      rangeThumbShape: RoundRangeSliderThumbShape(enabledThumbRadius: 12),
    ),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // --- BUG FIX: Safely initialize Firebase to survive Hot Restarts ---
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    if (!e.toString().contains('duplicate-app')) {
      rethrow;
    }
  }

  // --- 1. ENABLE OFFLINE PERSISTENCE ---
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );
  // -------------------------------------
  await CurrencyService().load();

  final prefs = await SharedPreferences.getInstance();
  final savedLang = prefs.getString('language_code');

  if (savedLang != null && savedLang.isNotEmpty) {
    try {
      await FirebaseAuth.instance.setLanguageCode(savedLang);
    } catch (_) {}
  }

  runApp(MyApp(initialLocale: savedLang != null ? Locale(savedLang) : null));
}

class MyApp extends StatefulWidget {
  final Locale? initialLocale;
  const MyApp({Key? key, this.initialLocale}) : super(key: key);

  static void setLocale(BuildContext context, Locale newLocale) {
    _MyAppState? state = context.findAncestorStateOfType<_MyAppState>();
    state?.setLocale(newLocale);
  }

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  Locale? _locale;
  late AppLinks _appLinks;

  @override
  void initState() {
    super.initState();
    _locale = widget.initialLocale; 
    _initDeepLinks(); 
  }

  Future<void> _initDeepLinks() async {
    _appLinks = AppLinks();

    // Check for initial link if app was closed
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        _handleDeepLink(initialUri);
      }
    } catch (e) {
      debugPrint("Initial link error: $e");
    }

    // Listen for new links while app is open/background
    _appLinks.uriLinkStream.listen((uri) {
      _handleDeepLink(uri);
    });
  }

  void _handleDeepLink(Uri uri) {
    // 1. Handle NEW Smart Links (e.g., https://rahnomaofficial.com/share.html?id=123)
    if (uri.path.contains('/share.html') && uri.queryParameters.containsKey('id')) {
      final propId = uri.queryParameters['id']!;
      _navigateToProperty(propId);
    }
    // 2. Fallback for OLD Custom Scheme (e.g., rahnoma://property/123)
    else if (uri.scheme == 'rahnoma' && uri.pathSegments.length > 1) {
      if (uri.pathSegments[0] == 'property') {
        final propId = uri.pathSegments[1];
        _navigateToProperty(propId);
      }
    }
  }

  Future<void> _navigateToProperty(String propId) async {
    try {
      // 1. Fetch Property Data
      final doc = await FirebaseFirestore.instance.collection('properties').doc(propId).get();
      
      if (doc.exists) {
        final property = Property.fromDoc(doc);

        // 2. Fetch Owner Verification (needed for Detail Screen)
        bool isVerified = false;
        if (property.ownerId.isNotEmpty) {
           final userDoc = await FirebaseFirestore.instance.collection('users').doc(property.ownerId).get();
           if (userDoc.exists) {
             isVerified = userDoc.data()?['isVerified'] ?? false;
           }
        }

        // 3. Navigate using Global Key
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => PropertyDetailScreen(
              property: property,
              isOwnerVerified: isVerified,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('Deep link navigation failed: $e');
    }
  }

  void setLocale(Locale locale) async {
    setState(() {
      _locale = locale;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language_code', locale.languageCode);
    
    try {
      await FirebaseAuth.instance.setLanguageCode(locale.languageCode);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rahnoma',
      navigatorKey: navigatorKey, 
      debugShowCheckedModeBanner: false,
      
      locale: _locale ?? const Locale('en'),

      theme: fbLightTheme(),
      themeMode: ThemeMode.light,

      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FallbackCupertinoLocalizationsDelegate(),
      ],
      
      supportedLocales: const [
        Locale('en', ''),
        Locale('ps', ''),
        Locale('fa', ''),
      ],
      
      initialRoute: '/',
      routes: {
        '/': (_) => _Root(initialLocale: _locale), 
        '/home': (_) => const HomeScreen(),
        '/auth': (_) => const AuthScreen(),
        '/verify-email': (_) => const VerifyEmailScreen(),
        '/create': (_) => const CreatePropertyScreen(),
        '/LanguageScreen': (_) => const LanguageScreen(),
        '/language': (_) => const LanguageScreen(),
        '/favorites': (_) => const FavoritesScreen(),
        '/profile': (_) => const ProfileScreen(),
        '/my-posts': (_) => const MyPostsScreen(),
        '/about': (_) => const AboutUsScreen(),
      },
    );
  }
}

// --- CONVERTED TO STATEFUL WIDGET FOR UPDATE CHECK ---
class _Root extends StatefulWidget {
  final Locale? initialLocale;
  const _Root({Key? key, this.initialLocale}) : super(key: key);

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  @override
  void initState() {
    super.initState();
    // Check for updates as soon as the root screen finishes rendering
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateService().checkVersion(context);
    });
  }

  bool _needsEmailVerification(User u) {
    final isPasswordUser = u.providerData.any((p) => p.providerId == 'password');
    return isPasswordUser && !u.emailVerified;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.initialLocale == null) return const LanguageScreen();

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final user = snap.data;
        if (user == null) return const AuthScreen();
        if (_needsEmailVerification(user)) return const VerifyEmailScreen();
        return const HomeScreen();
      },
    );
  }
}

class FallbackCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const FallbackCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => ['ps', 'fa'].contains(locale.languageCode);

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      DefaultCupertinoLocalizations.load(const Locale('en'));

  @override
  bool shouldReload(FallbackCupertinoLocalizationsDelegate old) => false;
}