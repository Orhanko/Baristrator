import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'bloc/auth/auth_cubit.dart';
import 'bloc/auth/auth_state.dart' as auth;
import 'bloc/theme/theme_cubit.dart';
import 'bloc/venue/venue_cubit.dart';
import 'widgets/global_app_resume_listener.dart';
import 'screens/login_screen.dart';
import 'screens/force_change_password_screen.dart';
import 'screens/reset_password_recovery_screen.dart';
import 'screens/admin_dashboard.dart';
import 'screens/manager/manager_dashboard.dart';
import 'screens/employee/employee_dashboard.dart';
import 'screens/connection_error_screen.dart';

/// Shared startup: initializes Supabase then runs the app.
Future<void> runBaristrator({
  required String supabaseUrl,
  required String supabaseAnonKey,
}) async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);

  print('Initializing Supabase...'); // Debug
  await Supabase.initialize(
    url: supabaseUrl,
    anonKey: supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(
      autoRefreshToken: true,
    ),
  );
  print('Supabase initialized successfully'); // Debug

  runApp(const BaristratorApp());
}

class BaristratorApp extends StatelessWidget {
  const BaristratorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (context) => AuthCubit()),
        BlocProvider(create: (context) => ThemeModeCubit()),
        BlocProvider(create: (context) => VenueCubit()),
      ],
      child: GlobalAppResumeListener(
        child: BlocBuilder<ThemeModeCubit, ThemeMode>(
        builder: (context, themeMode) {
          final seed = const Color(0xff8e6a55);

          final lightTheme = ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: seed,
              brightness: Brightness.light,
            ),
            scaffoldBackgroundColor: const Color(0xfff5f5f5),
            appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              elevation: 0,
              scrolledUnderElevation: 1,
            ),
            navigationBarTheme: NavigationBarThemeData(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
              elevation: 0,
              height: 72,
              indicatorColor: const Color(0xfff1e9e3),
              indicatorShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return const Color(0xff8e6a55).withValues(alpha: 0.08);
                }
                if (states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.focused)) {
                  return const Color(0xff8e6a55).withValues(alpha: 0.04);
                }
                return Colors.transparent;
              }),
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                final selected = states.contains(WidgetState.selected);
                return TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? const Color(0xff8e6a55)
                      : const Color(0xff9e9e9e),
                );
              }),
              iconTheme: WidgetStateProperty.resolveWith((states) {
                final selected = states.contains(WidgetState.selected);
                return IconThemeData(
                  size: 24,
                  color: selected
                      ? const Color(0xff8e6a55)
                      : const Color(0xff9e9e9e),
                );
              }),
            ),
            cardColor: Colors.white,
            useMaterial3: true,
            shadowColor: Colors.grey.withValues(alpha: 0.15),
          );

          final darkTheme = ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: seed,
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: const Color.fromARGB(255, 32, 32, 32),
            appBarTheme: const AppBarTheme(
              backgroundColor: Color.fromARGB(255, 52, 52, 52),
              foregroundColor: Colors.white,
              elevation: 0,
              scrolledUnderElevation: 1,
            ),
            navigationBarTheme: NavigationBarThemeData(
              backgroundColor: const Color.fromARGB(255, 52, 52, 52),
              surfaceTintColor: Colors.transparent,
              shadowColor: Colors.transparent,
              elevation: 0,
              height: 72,
              indicatorColor: const Color(0xffe7b48a).withValues(alpha: 0.18),
              indicatorShape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return const Color(0xffe7b48a).withValues(alpha: 0.08);
                }
                if (states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.focused)) {
                  return const Color(0xffe7b48a).withValues(alpha: 0.04);
                }
                return Colors.transparent;
              }),
              labelTextStyle: WidgetStateProperty.resolveWith((states) {
                final selected = states.contains(WidgetState.selected);
                return TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? const Color(0xffe7b48a)
                      : const Color(0xff9e9e9e),
                );
              }),
              iconTheme: WidgetStateProperty.resolveWith((states) {
                final selected = states.contains(WidgetState.selected);
                return IconThemeData(
                  size: 24,
                  color: selected
                      ? const Color(0xffe7b48a)
                      : const Color(0xff9e9e9e),
                );
              }),
            ),
            cardColor: const Color.fromARGB(255, 38, 38, 38),
            snackBarTheme: const SnackBarThemeData(
              behavior: SnackBarBehavior.floating,
            ),
            useMaterial3: true,
            shadowColor: Colors.black.withValues(alpha: 0.25),
          );

          return MaterialApp(
            title: 'Baristrator',
            debugShowCheckedModeBanner: false,
            themeMode: themeMode,
            theme: lightTheme,
            darkTheme: darkTheme,
            home: const AuthWrapper(),
          );
        },
      ),
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthCubit, auth.AuthState>(
      builder: (context, state) {
        if (state is auth.AuthLoading || state is auth.AuthInitial) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (state is auth.AuthPasswordRecovery) {
          return const ResetPasswordRecoveryScreen();
        }

        if (state is auth.AuthMustChangePassword) {
          return ForceChangePasswordScreen(state: state);
        }

        if (state is auth.AuthConnectionError) {
          return ConnectionErrorScreen(message: state.message);
        }

        if (state is auth.AuthAuthenticated) {
          if (state.isSystemAdmin) {
            return const AdminDashboard();
          } else if (state.isEmployee) {
            return EmployeeDashboard(
              venueId: state.venueId!,
              venueName: state.venueName ?? 'ugostiteljski objekat',
              userName: state.userName,
            );
          } else {
            return ManagerDashboard(
              venueId: state.venueId!,
              venueName: state.venueName ?? 'ugostiteljski objekat',
              userName: state.userName,
            );
          }
        }

        return const LoginScreen();
      },
    );
  }
}
