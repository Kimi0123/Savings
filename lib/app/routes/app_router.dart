import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/enums/activity_kind.dart';
import '../../features/authentication/domain/entities/auth_state.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../features/authentication/presentation/screens/forgot_password_screen.dart';
import '../../features/authentication/presentation/screens/login_screen.dart';
import '../../features/authentication/presentation/screens/register_screen.dart';
import '../../features/authentication/presentation/screens/splash_screen.dart';
import '../../features/authentication/presentation/screens/verify_email_screen.dart';
import '../../features/authentication/presentation/screens/welcome_screen.dart';
import '../../features/contributions/presentation/screens/contribution_period_screen.dart';
import '../../features/contributions/presentation/screens/contributions_screen.dart';
import '../../features/payments/presentation/screens/my_payments_screen.dart';
import '../../features/payments/presentation/screens/submit_payment_screen.dart';
import '../../features/payments/presentation/screens/verify_payments_screen.dart';
import '../../features/dashboard/presentation/screens/home_screen.dart';
import '../../features/approvals/presentation/screens/approval_detail_screen.dart';
import '../../features/approvals/presentation/screens/approvals_screen.dart';
import '../../features/approvals/presentation/screens/new_approval_screen.dart';
import '../../features/group/presentation/screens/group_details_screen.dart';
import '../../features/group/presentation/screens/group_setup_screen.dart';
import '../../features/group/presentation/screens/create_group_screen.dart';
import '../../features/group/presentation/screens/join_group_screen.dart';
import '../../features/group/presentation/screens/invitations_screen.dart';
import '../../features/group/presentation/screens/group_settings_screen.dart';
import '../../features/members/presentation/screens/member_detail_screen.dart';
import '../../features/members/presentation/screens/members_screen.dart';
import '../../features/notifications/presentation/screens/updates_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/reports/presentation/screens/reports_screen.dart';
import '../../features/reports/presentation/screens/monthly_report_screen.dart';
import '../../features/reports/presentation/screens/member_report_screen.dart';
import '../../features/reports/presentation/screens/annual_report_screen.dart';
import '../../features/reports/presentation/screens/outflow_report_screen.dart';
import '../../features/reports/presentation/screens/reconciliation_screen.dart';
import '../../features/transactions/presentation/screens/activity_screen.dart';
import '../../features/transactions/presentation/screens/record_transaction_screen.dart';
import '../../features/transactions/presentation/screens/transaction_detail_screen.dart';
import '../shell/app_shell.dart';
import 'auth_redirect.dart';
import 'route_names.dart';

class _AuthRefreshNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

/// Factory function creating the application [GoRouter].
GoRouter createRouter({
  String initialLocation = RouteNames.splashPath,
  Listenable? refreshListenable,
  AuthState Function()? readAuthState,
  Ref? ref,
}) {
  Listenable? actualRefreshListenable = refreshListenable;
  AuthState Function()? actualReadAuthState = readAuthState;

  if (ref != null) {
    final notifier = _AuthRefreshNotifier();
    ref.listen<AuthState>(authControllerProvider, (_, _) {
      notifier.notify();
    });
    ref.onDispose(notifier.dispose);
    actualRefreshListenable = notifier;
    actualReadAuthState = () => ref.read(authControllerProvider);
  }

  return GoRouter(
    initialLocation: initialLocation,
    refreshListenable: actualRefreshListenable,
    redirect: (context, state) {
      if (actualReadAuthState == null) return null;
      return resolveAuthRedirect(
        auth: actualReadAuthState(),
        location: state.uri.path,
      );
    },
    routes: [
      GoRoute(
        name: RouteNames.splash,
        path: RouteNames.splashPath,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        name: RouteNames.welcome,
        path: RouteNames.welcomePath,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        name: RouteNames.login,
        path: RouteNames.loginPath,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        name: RouteNames.register,
        path: RouteNames.registerPath,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        name: RouteNames.forgotPassword,
        path: RouteNames.forgotPasswordPath,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        name: RouteNames.verifyEmail,
        path: RouteNames.verifyEmailPath,
        builder: (context, state) => const VerifyEmailScreen(),
      ),
      GoRoute(
        name: RouteNames.groupSetup,
        path: RouteNames.groupSetupPath,
        builder: (context, state) => const GroupSetupScreen(),
        routes: [
          GoRoute(
            name: RouteNames.createGroup,
            path: 'create',
            builder: (context, state) => const CreateGroupScreen(),
          ),
          GoRoute(
            name: RouteNames.joinGroup,
            path: 'join',
            builder: (context, state) => const JoinGroupScreen(),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: RouteNames.home,
                path: RouteNames.homePath,
                builder: (context, state) => const HomeScreen(),
                routes: [
                  GoRoute(
                    name: RouteNames.contributions,
                    path: 'contributions',
                    builder: (context, state) => const ContributionsScreen(),
                    routes: [
                      GoRoute(
                        name: RouteNames.verifyPayments,
                        path: 'verify',
                        builder: (context, state) =>
                            const VerifyPaymentsScreen(),
                      ),
                      GoRoute(
                        name: RouteNames.myPayments,
                        path: 'payments',
                        builder: (context, state) => const MyPaymentsScreen(),
                      ),
                      GoRoute(
                        name: RouteNames.contributionPeriod,
                        path: ':periodId',
                        builder: (context, state) => ContributionPeriodScreen(
                          periodId: state.pathParameters['periodId'] ?? '',
                        ),
                        routes: [
                          GoRoute(
                            name: RouteNames.submitPayment,
                            path: 'pay',
                            builder: (context, state) => SubmitPaymentScreen(
                              periodId: state.pathParameters['periodId'] ?? '',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  GoRoute(
                    name: RouteNames.approvals,
                    path: 'approvals',
                    builder: (context, state) => const ApprovalsScreen(),
                    routes: [
                      GoRoute(
                        name: RouteNames.newApproval,
                        path: 'new',
                        builder: (context, state) => const NewApprovalScreen(),
                      ),
                      GoRoute(
                        name: RouteNames.approvalDetail,
                        path: ':requestId',
                        builder: (context, state) => ApprovalDetailScreen(
                          requestId: state.pathParameters['requestId'] ?? '',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: RouteNames.members,
                path: RouteNames.membersPath,
                builder: (context, state) => const MembersScreen(),
                routes: [
                  GoRoute(
                    name: RouteNames.memberDetail,
                    path: ':memberId',
                    builder: (context, state) {
                      final memberId = state.pathParameters['memberId'] ?? '';
                      return MemberDetailScreen(memberId: memberId);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: RouteNames.activity,
                path: RouteNames.activityPath,
                builder: (context, state) => const ActivityScreen(),
                routes: [
                  GoRoute(
                    name: RouteNames.recordTransaction,
                    path: 'record',
                    builder: (context, state) =>
                        const RecordTransactionScreen(),
                  ),
                  GoRoute(
                    name: RouteNames.activityDetail,
                    path: ':transactionId',
                    builder: (context, state) {
                      final transactionId =
                          state.pathParameters['transactionId'] ?? '';
                      return TransactionDetailScreen(
                        transactionId: transactionId,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: RouteNames.updates,
                path: RouteNames.updatesPath,
                builder: (context, state) => const UpdatesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: RouteNames.profile,
                path: RouteNames.profilePath,
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    name: RouteNames.groupDetails,
                    path: 'group',
                    builder: (context, state) => const GroupDetailsScreen(),
                    routes: [
                      GoRoute(
                        name: RouteNames.groupInvitations,
                        path: 'invitations',
                        builder: (context, state) => const InvitationsScreen(),
                      ),
                      GoRoute(
                        name: RouteNames.groupSettings,
                        path: 'settings',
                        builder: (context, state) =>
                            const GroupSettingsScreen(),
                      ),
                      GoRoute(
                        name: RouteNames.reports,
                        path: 'reports',
                        builder: (context, state) => const ReportsScreen(),
                        routes: [
                          GoRoute(
                            name: RouteNames.reportMonthly,
                            path: 'monthly',
                            builder: (context, state) =>
                                const MonthlyReportScreen(),
                          ),
                          GoRoute(
                            name: RouteNames.reportMembers,
                            path: 'members',
                            builder: (context, state) =>
                                const MemberReportScreen(),
                          ),
                          GoRoute(
                            name: RouteNames.reportAnnual,
                            path: 'annual',
                            builder: (context, state) =>
                                const AnnualReportScreen(),
                          ),
                          GoRoute(
                            name: RouteNames.reportExpenses,
                            path: 'expenses',
                            builder: (context, state) =>
                                const OutflowReportScreen(
                                  kind: ActivityKind.expense,
                                ),
                          ),
                          GoRoute(
                            name: RouteNames.reportWithdrawals,
                            path: 'withdrawals',
                            builder: (context, state) =>
                                const OutflowReportScreen(
                                  kind: ActivityKind.withdrawal,
                                ),
                          ),
                          GoRoute(
                            name: RouteNames.reconciliation,
                            path: 'reconciliation',
                            builder: (context, state) =>
                                const ReconciliationScreen(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Riverpod provider exposing the application [GoRouter].
final routerProvider = Provider<GoRouter>((ref) {
  return createRouter(ref: ref);
});
