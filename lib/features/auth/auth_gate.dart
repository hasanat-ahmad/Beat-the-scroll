import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../data/firebase/auth_repository.dart';
import 'login_screen.dart';

/// Auth gate for Hasanat's navigation: signed-out users see login,
/// signed-in users see [signedIn].
class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.signedIn});

  final Widget signedIn;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthRepository.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        return user == null ? const LoginScreen() : signedIn;
      },
    );
  }
}
