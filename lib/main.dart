import 'utils/app_events.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'screens/login_screen.dart';
import 'screens/main_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");

  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  runApp(const EduTrackLMSApp());
}

class EduTrackLMSApp extends StatelessWidget {
  const EduTrackLMSApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EduTrack LMS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0A0E1A),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF2563EB),
          surface: Color(0xFF131B2E),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _activeRole;
  String? _currentUserPhone;
  String? _currentPassword;
  bool _isCheckingSession = true;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final savedRole = prefs.getString('cc_role');
    final savedPhone = prefs.getString('cc_phone');
    final savedPass = prefs.getString('cc_pass');
    final savedDemo = prefs.getBool('cc_demo') ?? false;

    if (mounted) {
      setState(() {
        if (savedRole != null && savedPhone != null && savedRole.isNotEmpty) {
          _activeRole = savedRole;
          _currentUserPhone = savedPhone;
          _currentPassword = savedPass ?? '';
        }
        isDemoMode = savedDemo;
        _isCheckingSession = false;
      });
    }
  }

  Future<void> _saveSession(String role, String phone, String password) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cc_role', role);
    await prefs.setString('cc_phone', phone);
    await prefs.setString('cc_pass', password);
    await prefs.setBool('cc_demo', isDemoMode);

    if (mounted) {
      setState(() {
        _activeRole = role;
        _currentUserPhone = phone;
        _currentPassword = password;
      });
    }
  }

  Future<void> _clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('cc_role');
    await prefs.remove('cc_phone');
    await prefs.remove('cc_pass');
    await prefs.remove('cc_demo');
    isDemoMode = false;

    if (mounted) {
      setState(() {
        _activeRole = null;
        _currentUserPhone = null;
        _currentPassword = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingSession) {
      return const Scaffold(
        backgroundColor: Color(0xFF0A0E1A),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF2563EB)),
        ),
      );
    }

    if (_activeRole == null) {
      return LoginScreen(
        onLoginSuccess: (role, phone, password) {
          _saveSession(role, phone, password);
        },
      );
    }

    return MainScreen(
      currentRole: _activeRole!,
      userEmail: _currentUserPhone!,
      userPassword: _currentPassword ?? '',
      onLogout: _clearSession,
    );
  }
}

