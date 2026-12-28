import 'package:flutter/material.dart';

import 'screens/home_shell.dart';
import 'screens/role_setup_screen.dart';
import 'state/ledger_store.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SoMitApp());
}

class SoMitApp extends StatefulWidget {
  const SoMitApp({super.key});

  @override
  State<SoMitApp> createState() => _SoMitAppState();
}

class _SoMitAppState extends State<SoMitApp> {
  final LedgerStore _store = LedgerStore();

  @override
  void initState() {
    super.initState();
    _store.init();
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sổ Mít',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(),
      home: AnimatedBuilder(
        animation: _store,
        builder: (context, _) {
          if (!_store.isReady) {
            return const Scaffold(
              backgroundColor: AppColors.creamBg,
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: AppColors.mossDark),
                    SizedBox(height: 16),
                    Text(
                      'Đang mở Sổ Mít...',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.mossDark,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          if (!_store.data.hasSelectedRole) {
            return RoleSetupScreen(store: _store);
          }

          return HomeShell(store: _store);
        },
      ),
    );
  }
}
