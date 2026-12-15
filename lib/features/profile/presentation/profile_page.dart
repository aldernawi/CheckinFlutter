import 'package:checkin_flutter/features/auth/auth_repository.dart';
import 'package:checkin_flutter/core/services/external_link_service.dart';
import 'package:checkin_flutter/core/theme/app_colors.dart';
import 'package:checkin_flutter/features/profile/profile_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(profileProvider.notifier).loadProfile();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(profileProvider);
    final employee = state.employee;

    return Scaffold(
      appBar: AppBar(title: const Text('الملف الشخصي')),
      body: RefreshIndicator(
        onRefresh: () =>
            ref.read(profileProvider.notifier).loadProfile(forceRefresh: true),
        child: employee == null && state.status == ProfileLoadStatus.loading
            ? ListView(
                children: const [
                  SizedBox(height: 260),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : employee == null
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 160),
                  const Icon(Icons.error_outline, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    state.errorMessage ?? 'تعذر تحميل الملف الشخصي',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => ref
                        .read(profileProvider.notifier)
                        .loadProfile(forceRefresh: true),
                    child: const Text('إعادة المحاولة'),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const CircleAvatar(
                    radius: 50,
                    backgroundColor: AppColors.primary,
                    child: Icon(
                      Icons.person,
                      size: 50,
                      color: AppColors.surface,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    employee.fullNameAr?.trim().isNotEmpty == true
                        ? employee.fullNameAr!
                        : employee.fullName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    employee.jobTitle?.trim().isNotEmpty == true
                        ? employee.jobTitle!
                        : employee.employeeNumber,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (employee.nationalId?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 4),
                    Text(
                      'الرقم الوطني: ${employee.nationalId}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  if (state.errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      'تُعرض آخر بيانات محفوظة. ${state.errorMessage}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.warningText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  _menu(Icons.edit_outlined, 'تعديل الملف الشخصي', () async {
                    await context.push('/edit-profile');
                    if (mounted) {
                      await ref
                          .read(profileProvider.notifier)
                          .loadProfile(forceRefresh: true);
                    }
                  }),
                  _menu(
                    Icons.lock_outline,
                    'تغيير كلمة المرور',
                    () => context.push('/change-password'),
                  ),
                  _menu(
                    Icons.phone_android_outlined,
                    'الأجهزة المسجلة',
                    () => context.push('/devices'),
                  ),
                  _menu(
                    Icons.settings_outlined,
                    'الإعدادات',
                    () => context.push('/settings'),
                  ),
                  const SizedBox(height: 16),
                  const Padding(
                    padding: EdgeInsetsDirectional.only(start: 4, bottom: 8),
                    child: Text(
                      'الدعم والخصوصية',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  _menu(
                    Icons.privacy_tip_outlined,
                    'سياسة الخصوصية',
                    () => _openExternalLink(AppExternalLinks.privacy),
                  ),
                  _menu(
                    Icons.support_agent_outlined,
                    'الدعم',
                    () => _openExternalLink(AppExternalLinks.support),
                  ),
                  _menu(
                    Icons.person_remove_outlined,
                    'طلب حذف الحساب',
                    () => _openExternalLink(AppExternalLinks.deleteAccount),
                    isDanger: true,
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () async {
                        await ref.read(authRepositoryProvider).logout();
                        if (context.mounted) context.go('/login');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        foregroundColor: AppColors.surface,
                      ),
                      child: const Text('تسجيل الخروج'),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _openExternalLink(Uri uri) async {
    final opened = await ExternalLinkService().open(uri);
    if (!mounted || opened) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تعذر فتح الرابط، يرجى المحاولة مرة أخرى.')),
    );
  }

  Widget _menu(
    IconData icon,
    String title,
    VoidCallback onTap, {
    bool isDanger = false,
  }) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      leading: Icon(
        icon,
        color: isDanger ? AppColors.danger : AppColors.primary,
      ),
      title: Text(
        title,
        style: TextStyle(color: isDanger ? AppColors.dangerText : null),
      ),
      trailing: const Icon(Icons.chevron_left),
      onTap: onTap,
    ),
  );
}
