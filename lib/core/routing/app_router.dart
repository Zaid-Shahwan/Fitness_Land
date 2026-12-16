import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/application/auth_providers.dart';
import '../../features/authentication/presentation/forgot_password_page.dart';
import '../../features/authentication/presentation/verify_email_page.dart';
import '../../features/authentication/presentation/account_access_page.dart';
import '../../features/admin/admin_page.dart';
import '../../features/authentication/presentation/sign_in_page.dart';
import '../../features/authentication/presentation/sign_up_page.dart';
import '../../features/profile/profile_page.dart';
import '../../features/membership/membership_page.dart';
import '../../features/home/member_home_page.dart';
import '../../features/workouts/workouts_page.dart';
import '../../features/shell/main_shell.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/progress/progress_page.dart';
import 'app_routes.dart';
import '../../features/trainer/trainer_page.dart';

/// Routes accessible without an authenticated Firebase user.
const Set<String> _publicRoutes = {
  AppRoutes.signIn,
  AppRoutes.signUp,
  AppRoutes.forgotPassword,
  AppRoutes.adminPasswordReset,
};

/// Handles authentication-based navigation.
String? _redirect(Ref ref, GoRouterState state) {
  final auth = ref.read(authStateProvider);
  final location = state.matchedLocation;

  // Wait until Firebase finishes restoring the authentication state.
  if (auth.isLoading && !auth.hasValue) {
    return location == AppRoutes.splash ? null : AppRoutes.splash;
  }

  final isSignedIn = auth.value != null;
  final isPublicRoute = _publicRoutes.contains(location);

  // Unauthenticated users can access only public routes.
  if (!isSignedIn) {
    return isPublicRoute ? null : AppRoutes.signIn;
  }

  final access = ref.read(accountAccessProvider);
  if ((access.isLoading && !access.hasValue) ||
      (access.value?['_sessionUid'] != null &&
          access.value?['_sessionUid'] != auth.value?.uid)) {
    return location == AppRoutes.splash ? null : AppRoutes.splash;
  }
  if (access.value?['requiresVerification'] == true) {
    return location == AppRoutes.verifyEmail ? null : AppRoutes.verifyEmail;
  }
  if (access.hasError || access.value?['allowed'] != true) {
    return location == AppRoutes.accountAccess ? null : AppRoutes.accountAccess;
  }
  final role = access.value?['role'];
  final destination = role == 'admin'
      ? AppRoutes.admin
      : role == 'trainer'
      ? AppRoutes.trainer
      : AppRoutes.home;
  if (role == 'trainer' && location != AppRoutes.trainer) {
    return AppRoutes.trainer;
  }
  if (role != 'trainer' && location == AppRoutes.trainer) return destination;
  if (location == AppRoutes.admin && role != 'admin') return destination;
  if (isPublicRoute ||
      location == AppRoutes.splash ||
      location == AppRoutes.verifyEmail ||
      location == AppRoutes.accountAccess) {
    return destination;
  }

  return null;
}

/// Creates and manages the application's GoRouter.
final routerProvider = Provider<GoRouter>((ref) {
  // Recreate navigation on account switches, disposing role screens and dialogs.
  ref.watch(authStateProvider.select((state) => state.value?.uid));
  final refreshNotifier = ValueNotifier<int>(0);

  ref.listen(authStateProvider, (previous, next) {
    refreshNotifier.value++;
  });

  ref.listen(accountAccessProvider, (previous, next) {
    refreshNotifier.value++;
  });

  ref.onDispose(refreshNotifier.dispose);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: refreshNotifier,
    redirect: (context, state) => _redirect(ref, state),
    routes: [
      // ---------------------------------------------------------------
      // Authentication routes
      // ---------------------------------------------------------------
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.signIn,
        builder: (context, state) => const SignInPage(),
      ),
      GoRoute(
        path: AppRoutes.signUp,
        builder: (context, state) => SignUpPage(
          initialMember: state.extra is String ? state.extra as String : null,
        ),
      ),
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (context, state) => const VerifyEmailPage(),
      ),
      GoRoute(
        path: AppRoutes.accountAccess,
        builder: (context, state) => const AccountAccessPage(),
      ),
      GoRoute(
        path: AppRoutes.admin,
        builder: (context, state) =>
            AdminPage(key: ValueKey(ref.read(authStateProvider).value?.uid)),
      ),
      GoRoute(
        path: AppRoutes.trainer,
        builder: (context, state) =>
            TrainerPage(key: ValueKey(ref.read(authStateProvider).value?.uid)),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const SignUpPage(resetPassword: true),
      ),

      // ---------------------------------------------------------------
      // Main application shell
      // ---------------------------------------------------------------
      GoRoute(
        path: AppRoutes.adminPasswordReset,
        builder: (context, state) => const ForgotPasswordPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const MemberHomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.workouts,
                builder: (context, state) => const WorkoutsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.membership,
                builder: (context, state) => const MembershipPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.progress,
                builder: (context, state) => const ProgressPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(router.dispose);

  return router;
});
