import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'pages/login_page.dart';
import 'widgets/bottom_nav.dart';
import 'notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    debugPrint('Gagal memuat .env: $e');
  }

  final supabaseUrl = dotenv.env['SUPABASE_URL'] ?? '';
  final supabaseKey = dotenv.env['SUPABASE_ANON_KEY'] ?? '';

  if (supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty) {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseKey,
    );
  } else {
    debugPrint('ERROR: Supabase URL atau Anon Key kosong di .env!');
  }

  try {
    await NotificationService.initializeNotifications();
    final izinNotif = await NotificationService.requestNotificationPermission();
    if (izinNotif) {
      await NotificationService.jadwalkanPengingatHarian();
    }
  } catch (e) {
    debugPrint('Init notifikasi gagal: $e');
  }

  
  runApp(const RasaJogjaApp());
}

class RasaJogjaApp extends StatelessWidget {
  const RasaJogjaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rasa Jogja',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFB26B4A),
        scaffoldBackgroundColor: const Color(0xFFFAF4EC),
        textTheme: GoogleFonts.playfairDisplayTextTheme(
          Theme.of(context).textTheme,
        ).copyWith(
          bodyLarge: GoogleFonts.poppins(),
          bodyMedium: GoogleFonts.poppins(),
          bodySmall: GoogleFonts.poppins(),
          labelLarge: GoogleFonts.poppins(),
        ),
        appBarTheme: AppBarTheme(
          titleTextStyle: GoogleFonts.playfairDisplay(
            fontSize: 20,
            color: Colors.black87,
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.black87),
        ),
      ),
      home: const LoginPage(), 
    );
  }
}