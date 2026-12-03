import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/menu.dart';
import 'pages/crud_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/login_page.dart';
import 'pages/store_settings_page.dart';
import 'pages/roles_page.dart';
import 'pages/backup_page.dart';
import 'pages/sale_layout_page.dart';
import 'pages/employees_page.dart';
import 'shell/app_shell.dart';

void main() => runApp(const MyApp());

final router = GoRouter(
  initialLocation: '/',
  redirect: (context, state) async {
    final t = (await SharedPreferences.getInstance()).getString('token');
    final isPublicAuth = state.uri.path == '/login' || state.uri.path == '/register';
    if (t == null && !isPublicAuth) return '/login';
    if (t != null && isPublicAuth) return '/';
    return null;
  },
  routes: [
    GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
    GoRoute(path: '/register', builder: (_, __) => const LoginPage(registerMode: true)),
    ShellRoute(
      builder: (_, __, child) => AppShell(child: child),
      routes: [
        GoRoute(path: '/', builder: (_, __) => const DashboardPage()),
        GoRoute(path: '/store-settings', builder: (_, __) => const StoreSettingsPage()),
        GoRoute(path: '/roles', builder: (_, __) => const RolesPage()),
        GoRoute(path: '/backup', builder: (_, __) => const BackupPage()),
        GoRoute(path: '/layout', builder: (_, __) => const SaleLayoutPage()),
        GoRoute(path: '/employees', builder: (_, __) => const EmployeesPage()),
        for (final g in menu)
          for (final i in g.items)
            if (!['/store-settings','/roles','/backup','/layout','/employees'].contains(i.path))
              GoRoute(path: i.path, builder: (_, __) => CrudPage(i, key: ValueKey(i.path))),
      ],
    ),
  ],
);

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp.router(
    routerConfig: router,
    title: 'Restaurant POS',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorSchemeSeed: Colors.indigo,
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF5F6FA),
      cardTheme: const CardThemeData(color: Colors.white, elevation: 0),
    ),
  );
}