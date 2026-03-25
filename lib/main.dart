import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'logic/conversational_provider.dart';
import 'presentation/home_screen.dart';
import 'core/db/database.dart';

// Orenes Corporate Colors
class OrenesColors {
  static const Color primaryGreen = Color(0xFF006837);
  static const Color darkGreen = Color(0xFF004D2A);
  static const Color lightGreen = Color(0xFF4CAF50);
  static const Color accent = Color(0xFF00A651);
  static const Color background = Color(0xFFF5F5F5);
  static const Color surface = Colors.white;
  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF757575);
}

void main() {
  runApp(const OrenesMobileApp());
}

class OrenesMobileApp extends StatelessWidget {
  const OrenesMobileApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AppDatabase>(
          create: (_) => AppDatabase(),
          dispose: (_, db) => db.close(),
        ),
        ChangeNotifierProvider(
          create: (context) => ConversationalProvider(context.read<AppDatabase>()),
        ),
      ],
      child: MaterialApp(
        title: 'Orenes Mobile PoC',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: OrenesColors.primaryGreen,
            primary: OrenesColors.primaryGreen,
            secondary: OrenesColors.accent,
            surface: OrenesColors.surface,
          ),
          scaffoldBackgroundColor: OrenesColors.background,
          appBarTheme: const AppBarTheme(
            backgroundColor: OrenesColors.primaryGreen,
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          useMaterial3: true,
        ),
        home: const HomeScreen(),
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}