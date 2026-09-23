import 'package:checkin_flutter/core/models/request_models.dart';
import 'package:checkin_flutter/features/requests/requests_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:checkin_flutter/core/theme/app_colors.dart';

class RequestsPage extends ConsumerStatefulWidget {
  const RequestsPage({super.key});

  @override
  ConsumerState<RequestsPage> createState() => _RequestsPageState();
}

class _RequestsPageState extends ConsumerState<RequestsPage> {
  RequestStatus? _filter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(requestsProvider.notifier).loadRequests();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(requestsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('طلباتي'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => context.push('/new-request'),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildFilterChips(),
          Expanded(child: _buildBody(state)),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.surface,
        onPressed: () => context.push('/new-request'),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildFilterChips() {
    return SizedBox(
      height: 50,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          _buildChip('الكل', null),
          const SizedBox(width: 8),
          _buildChip('قيد الانتظار', RequestStatus.pending),
          const SizedBox(width: 8),
          _buildChip('موافق عليها', RequestStatus.approved),
          const SizedBox(width: 8),
          _buildChip('مرفوضة', RequestStatus.rejected),
          const SizedBox(width: 8),
          _buildChip('ملغاة', RequestStatus.cancelled),
        ],
      ),
    );
  }

  Widget _buildChip(String label, RequestStatus? status) {
    final isSelected = _filter == status;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        setState(() => _filter = status);
        ref.read(requestsProvider.notifier).loadRequests(statusFilter: status);
      },
      selectedColor: AppColors.primary,
      labelStyle: TextStyle(
        color: isSelected ? AppColors.surface : AppColors.textSecondary,
      ),
    );
  }

  Widget _buildBody(RequestsState state) {
    if (state.status == RequestsLoadStatus.loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (state.status == RequestsLoadStatus.error) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppColors.danger),
            const SizedBox(height: 16),
            Text(state.errorMessage ?? 'حدث خطأ'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () =>
                  ref.read(requestsProvider.notifier).loadRequests(),
              child: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      );
    }

    if (state.items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.inbox_outlined, size: 64, color: AppColors.border),
            const SizedBox(height: 16),
            const Text(
              'لا توجد طلبات',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.push('/new-request'),
              child: const Text('إنشاء طلب جديد'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.read(requestsProvider.notifier).loadRequests(),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: state.items.length,
        itemBuilder: (context, index) => _buildRequestCard(state.items[index]),
      ),
    );
  }

  Widget _buildRequestCard(RequestDto request) {
    final statusColor = _getStatusColor(request.status);
    final typeLabel = request.typeNameAr ?? request.typeName;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/request/${request.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      typeLabel,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      request.statusName,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.semanticText(statusColor),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                request.requestNumber,
                style: const TextStyle(fontSize: 13, color: AppColors.disabled),
              ),
              const SizedBox(height: 4),
              Text(
                request.reason,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: AppColors.disabled,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    request.effectiveDate,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.disabled,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getStatusColor(RequestStatus status) {
    switch (status) {
      case RequestStatus.pending:
        return AppColors.warning;
      case RequestStatus.approved:
        return AppColors.success;
      case RequestStatus.rejected:
        return AppColors.danger;
      case RequestStatus.cancelled:
        return AppColors.disabled;
    }
  }
}
