import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/application/auth_providers.dart';
import '../../features/authentication/presentation/forgot_password_page.dart';
import '../../features/authentication/presentation/phone_verification_page.dart';
import '../../features/authentication/presentation/sign_in_page.dart';
import '../../features/authentication/presentation/sign_up_page.dart';
import '../../features/profile/profile_page.dart';
import '../../features/shell/main_shell.dart';
import '../../features/splash/splash_screen.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/section_placeholder.dart';
import 'app_routes.dart';

/// Routes accessible without an authenticated Firebase user.
const Set<String> _publicRoutes = {
  AppRoutes.signIn,
  AppRoutes.signUp,
  AppRoutes.phoneVerification,
  AppRoutes.forgotPassword,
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

  // Keep the user on the phone verification route while activation
  // is in progress, even if Firebase authentication changes.
  if (location == AppRoutes.phoneVerification) {
    return null;
  }

  // Signed-in users should not return to sign-in or sign-up.
  if (isPublicRoute || location == AppRoutes.splash) {
    return AppRoutes.home;
  }

  return null;
}

/// Creates and manages the application's GoRouter.
final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ValueNotifier<int>(0);

  ref.listen(authStateProvider, (previous, next) {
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
        builder: (context, state) => const SignUpPage(),
      ),
      GoRoute(
        path: AppRoutes.phoneVerification,
        builder: (context, state) {
          final extra = state.extra;

          if (extra is! Map<String, dynamic>) {
            return const _InvalidVerificationSessionPage();
          }

          final verificationId = extra['verificationId'];
          final membershipNumber = extra['membershipNumber'];
          final phoneNumber = extra['phoneNumber'];
          final resendToken = extra['resendToken'];

          if (verificationId is! String ||
              membershipNumber is! String ||
              phoneNumber is! String) {
            return const _InvalidVerificationSessionPage();
          }

          return PhoneVerificationPage(
            verificationId: verificationId,
            membershipNumber: membershipNumber,
            phoneNumber: phoneNumber,
            resendToken: resendToken is int ? resendToken : null,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (context, state) => const ForgotPasswordPage(),
      ),

      // ---------------------------------------------------------------
      // Main application shell
      // ---------------------------------------------------------------
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => SectionPlaceholder(
                  title: AppLocalizations.of(context).navHome,
                  icon: Icons.home_outlined,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.workouts,
                builder: (context, state) => SectionPlaceholder(
                  title: AppLocalizations.of(context).navWorkouts,
                  icon: Icons.fitness_center,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.membership,
                builder: (context, state) => SectionPlaceholder(
                  title: AppLocalizations.of(context).navMembership,
                  icon: Icons.card_membership_outlined,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.progress,
                builder: (context, state) => SectionPlaceholder(
                  title: AppLocalizations.of(context).navProgress,
                  icon: Icons.insights_outlined,
                ),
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

/// Shown if the phone verification route receives invalid or missing data.
class _InvalidVerificationSessionPage extends StatelessWidget {
  const _InvalidVerificationSessionPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Phone Verification')),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Your verification session is invalid or expired. '
            'Please return to sign up and try again.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
