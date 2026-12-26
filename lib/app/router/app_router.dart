import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/responsive_shell.dart';
import '../../features/auth/presentation/auth_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/family_care/presentation/family_care_screen.dart';
import '../../features/medicines/domain/medicine.dart';
import '../../features/medicines/domain/scanned_medicine_data.dart';
import '../../features/medicines/presentation/add_medicine_screen.dart';
import '../../features/medicines/presentation/medicine_list_screen.dart';
import '../../features/medicines/presentation/medicine_verification_screen.dart';
import '../../features/medicines/presentation/scan_medicine_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../core/services/reminder_intelligence.dart';
import '../../features/reminders/presentation/history_screen.dart';
import '../../features/reminders/presentation/reminder_alert_screen.dart';
import '../../features/settings/presentation/account_management_screen.dart';
import '../../features/settings/presentation/notification_settings_screen.dart';
import '../../features/settings/presentation/profile_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/support/domain/support_ticket.dart';
import '../../features/support/presentation/support_admin_dashboard_screen.dart';
import '../../features/support/presentation/support_form_screen.dart';
import '../../features/support/presentation/support_hub_screen.dart';
import '../../features/support/presentation/support_ticket_detail_screen.dart';
import '../providers/app_providers.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);
  final profileState = ref.watch(userProfileProvider);

  return GoRouter(
    initialLocation: '/dashboard',
    redirect: (context, state) {
      if (authState.isLoading) return null;
      final user = authState.value;
      final loc = state.matchedLocation;

      if (user == null) {
        return loc == '/auth' ? null : '/auth';
      }

      if (profileState.isLoading) return null;
      final profile = profileState.value;
      final onboarded = profile?.onboardingCompleted ?? false;

      if (!onboarded && loc != '/onboarding') {
        return '/onboarding';
      }
      if (onboarded && (loc == '/auth' || loc == '/onboarding')) {
        return '/dashboard';
      }
      if (loc == '/auth') {
        return onboarded ? '/dashboard' : '/onboarding';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/auth',
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/medicines/add',
        builder: (context, state) {
          final scan = state.extra as ScannedMedicineData?;
          return AddMedicineScreen(initialScan: scan);
        },
      ),
      GoRoute(
        path: '/medicines/scan',
        builder: (context, state) => const ScanMedicineScreen(),
      ),
      GoRoute(
        path: '/medicines/verify',
        builder: (context, state) {
          final data = state.extra as ScannedMedicineData;
          return MedicineVerificationScreen(scanData: data);
        },
      ),
      GoRoute(
        path: '/medicines/edit',
        builder: (context, state) {
          final med = state.extra as Medicine?;
          return AddMedicineScreen(existingMedicine: med);
        },
      ),
      GoRoute(
        path: '/reminder-alert',
        builder: (context, state) {
          final content = state.extra as SlotNotificationContent;
          return ReminderAlertScreen(content: content);
        },
      ),
      ShellRoute(
        builder: (context, state, child) => ResponsiveShell(
          currentLocation: state.matchedLocation,
          child: child,
        ),
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/medicines',
            builder: (context, state) => const MedicineListScreen(),
          ),
          GoRoute(
            path: '/history',
            builder: (context, state) => const HistoryScreen(),
          ),
          GoRoute(
            path: '/family',
            builder: (context, state) => const FamilyCareScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            path: '/settings',
            builder: (context, state) => const SettingsScreen(),
          ),
          GoRoute(
            path: '/account-management',
            builder: (context, state) => const AccountManagementScreen(),
          ),
          GoRoute(
            path: '/notification-settings',
            builder: (context, state) => const NotificationSettingsScreen(),
          ),
          GoRoute(
            path: '/support',
            builder: (context, state) => const SupportHubScreen(),
          ),
          GoRoute(
            path: '/support/new',
            builder: (context, state) {
              final cat = state.extra as String?;
              return SupportFormScreen(initialCategory: cat);
            },
          ),
          GoRoute(
            path: '/support/ticket',
            builder: (context, state) {
              final ticket = state.extra as SupportTicket;
              return SupportTicketDetailScreen(ticket: ticket);
            },
          ),
          GoRoute(
            path: '/support/admin',
            builder: (context, state) => const SupportAdminDashboardScreen(),
          ),
        ],
      ),
    ],
  );
});
