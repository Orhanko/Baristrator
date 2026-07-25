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
            bottomNavigationBarTheme: const BottomNavigationBarThemeData(
              backgroundColor: Colors.white,
              unselectedItemColor: Colors.grey,
              selectedItemColor: const Color(0xff8e6a55),
              unselectedIconTheme: const IconThemeData(color: Colors.grey),
              showUnselectedLabels: true,
              showSelectedLabels: true,
              type: BottomNavigationBarType.shifting,
              elevation: 2,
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
            bottomNavigationBarTheme: const BottomNavigationBarThemeData(
              backgroundColor: Color.fromARGB(255, 52, 52, 52),
              unselectedItemColor: Colors.grey,
              selectedItemColor: const Color(0xffe7b48a),
              unselectedIconTheme: const IconThemeData(color: Colors.grey),
              showUnselectedLabels: true,
              showSelectedLabels: true,
              type: BottomNavigationBarType.shifting,
              elevation: 2,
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
