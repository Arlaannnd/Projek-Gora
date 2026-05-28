import 'package:flutter/material.dart';
import 'pages/login_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'pages/home_page.dart';
import 'pages/jadwal_page.dart';
import 'pages/booking_page.dart';
import 'pages/profile_page.dart';
import 'services/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://naqkmhunigndpgumfcsy.supabase.co',
    anonKey: 'sb_publishable_9zDXU1HMeXCGfiqWMpDnTw_UvhmB4KH',
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'GORA',
      initialRoute: '/',
      routes: {
        '/': (context) => const SplashHandler(),
        '/login': (context) => const LoginPage(),
        '/home': (context) => const HomePage(),
        '/jadwal': (context) => const JadwalPage(),
        '/booking': (context) => const BookingPage(),
        '/profile': (context) => const ProfilePage(),
      },
    );
  }
}

class SplashHandler extends StatefulWidget {
  const SplashHandler({super.key});
  @override
  State<SplashHandler> createState() => _SplashHandlerState();
}

class _SplashHandlerState extends State<SplashHandler> {
  @override
  void initState() {
    super.initState();
    _checkLogin();
  }

  void _checkLogin() async {
    final bool loggedIn = await AuthService.instance.isLoggedIn();
    if (!mounted) return;

    if (loggedIn) {
      if (ModalRoute.of(context)?.settings.name == '/') {
        Navigator.pushReplacementNamed(context, '/home');
      }
    } else {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.white,
      body: Center(child: CircularProgressIndicator(color: Color(0xFFFF6600))),
    );
  }
}
