import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'services/sso_auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final authService = SsoAuthService();
  final loggedIn = await authService.hasValidSession();

  runApp(MyApp(isLoggedIn: loggedIn));
}

class MyApp extends StatelessWidget {
  final bool isLoggedIn;

  const MyApp({super.key, required this.isLoggedIn});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter SSO Client',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.blue, useMaterial3: true),
      home: isLoggedIn ? const HomeScreen() : const LoginScreen(),
    );
  }
}
