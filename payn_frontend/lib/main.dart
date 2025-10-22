import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'utils/app_theme.dart';

void main() {
  runApp(const PaynApp());
}

class PaynApp extends StatelessWidget {
  const PaynApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Payn',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: const LoginScreen(),
    );
  }
}