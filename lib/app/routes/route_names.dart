/// Named routes and paths for application navigation.
abstract final class RouteNames {
  static const String splash = 'splash';
  static const String splashPath = '/splash';

  static const String welcome = 'welcome';
  static const String welcomePath = '/welcome';

  static const String login = 'login';
  static const String loginPath = '/login';

  static const String register = 'register';
  static const String registerPath = '/register';

  static const String forgotPassword = 'forgot-password';
  static const String forgotPasswordPath = '/forgot-password';

  static const String verifyEmail = 'verify-email';
  static const String verifyEmailPath = '/verify-email';

  static const String groupSetup = 'group-setup';
  static const String groupSetupPath = '/group-setup';
  static const String createGroup = 'create-group';
  static const String createGroupPath = '/group-setup/create';
  static const String joinGroup = 'join-group';
  static const String joinGroupPath = '/group-setup/join';

  static const String home = 'home';
  static const String homePath = '/home';
  static const String contributions = 'contributions';
  static const String contributionsPath = '/home/contributions';
  static const String approvals = 'approvals';
  static const String approvalsPath = '/home/approvals';
  static const String newApproval = 'new-approval';
  static const String newApprovalPath = '/home/approvals/new';
  static const String approvalDetail = 'approval-detail';
  static const String approvalDetailPathPattern = '/home/approvals/:requestId';

  static String approvalDetailPath(String requestId) =>
      '/home/approvals/$requestId';
  static const String verifyPayments = 'verify-payments';
  static const String verifyPaymentsPath = '/home/contributions/verify';
  static const String myPayments = 'my-payments';
  static const String myPaymentsPath = '/home/contributions/payments';
  static const String contributionPeriod = 'contribution-period';
  static const String contributionPeriodPathPattern =
      '/home/contributions/:periodId';

  /// Builds the concrete path for a contribution period.
  static String contributionPeriodPath(String periodId) =>
      '/home/contributions/$periodId';
  static const String submitPayment = 'submit-payment';

  /// Builds the concrete path for submitting a payment for [periodId].
  static String submitPaymentPath(String periodId) =>
      '/home/contributions/$periodId/pay';

  static const String members = 'members';
  static const String membersPath = '/members';

  static const String memberDetail = 'member-detail';
  static const String memberDetailPathPattern = '/members/:memberId';

  /// Builds the concrete route path for a specific member detail.
  static String memberDetailPath(String memberId) => '/members/$memberId';

  static const String activity = 'activity';
  static const String activityPath = '/activity';

  static const String recordTransaction = 'record-transaction';
  static const String recordTransactionPath = '/activity/record';

  static const String activityDetail = 'activity-detail';
  static const String activityDetailPathPattern = '/activity/:transactionId';

  /// Builds the concrete route path for a specific transaction detail.
  static String activityDetailPath(String transactionId) =>
      '/activity/$transactionId';

  static const String updates = 'updates';
  static const String updatesPath = '/updates';

  static const String profile = 'profile';
  static const String profilePath = '/profile';

  static const String groupDetails = 'group-details';
  static const String groupDetailsPath = '/profile/group';
  static const String groupInvitations = 'group-invitations';
  static const String groupInvitationsPath = '/profile/group/invitations';
  static const String groupSettings = 'group-settings';
  static const String groupSettingsPath = '/profile/group/settings';
  static const String reports = 'reports';
  static const String reportsPath = '/profile/group/reports';
  static const String reportMonthly = 'report-monthly';
  static const String reportMonthlyPath = '/profile/group/reports/monthly';
  static const String reportMembers = 'report-members';
  static const String reportMembersPath = '/profile/group/reports/members';
  static const String reportAnnual = 'report-annual';
  static const String reportAnnualPath = '/profile/group/reports/annual';
  static const String reportExpenses = 'report-expenses';
  static const String reportExpensesPath = '/profile/group/reports/expenses';
  static const String reportWithdrawals = 'report-withdrawals';
  static const String reportWithdrawalsPath =
      '/profile/group/reports/withdrawals';
  static const String reconciliation = 'reconciliation';
  static const String reconciliationPath =
      '/profile/group/reports/reconciliation';
}
