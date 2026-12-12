import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/contracts/contracts.dart';
import '../core/contracts/dev_fixture.dart';
import 'auth_gate.dart';
import 'theme.dart';

class BeatTheScrollApp extends StatefulWidget {
  const BeatTheScrollApp({super.key});

  @override
  State<BeatTheScrollApp> createState() => _BeatTheScrollAppState();
}

class _BeatTheScrollAppState extends State<BeatTheScrollApp> {
  // TODO(danial): replace with the Firebase implementations from
  // lib/data/firebase/ when they land. The development fixture must not ship.
  final _backend = DevFixtureBackend();

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthService>.value(value: _backend),
        Provider<ProfileRepository>.value(value: _backend),
        Provider<SessionRepository>.value(value: _backend),
      ],
      child: MaterialApp(
        title: 'Beat the Scroll',
        debugShowCheckedModeBanner: false,
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        home: const AuthGate(),
      ),
    );
  }
}
