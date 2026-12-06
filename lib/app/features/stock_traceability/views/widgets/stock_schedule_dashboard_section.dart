import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/internet_status_stream_provider.dart';
import '../../../../core/services/navigation/app_router.dart';
import '../../../../core/themes/app_theme.dart';
import '../../models/stock_schedule_models.dart';
import '../../providers/stock_schedule_providers.dart';
import 'stock_schedule_card.dart';

class StockScheduleDashboardSection extends ConsumerWidget {
  const StockScheduleDashboardSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(nextStockScheduleProvider);
    final hasInternet = ref.watch(hasInternetConnectionProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Visit Schedule',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => context.push(Routes.stockScheduleList),
              child: const Text(
                'View all',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _ScheduleSurface(
          onTap: entry == null
              ? null
              : () =>
                    context.push(Routes.stockScheduleDetails, extra: entry.id),
          child: Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 22,
                color: Color(0xFFA1A1AA),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry == null
                                ? 'No visit planned'
                                : formatScheduleDate(entry.plannedDate),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (entry != null) ...[
                          const SizedBox(width: 6),
                          StockScheduleStatusChip(
                            status: stockScheduleStatusLabel(
                              entry,
                              DateTime.now(),
                            ),
                            darkBackground: true,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      entry == null
                          ? hasInternet
                                ? 'Plan your next field visit.'
                                : 'Connect to plan a visit.'
                          : '${entry.location} · ${entry.plannedGrowers} growers',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.3,
                        color: Color(0xFFA1A1AA),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: hasInternet
                    ? 'New visit plan'
                    : 'Connect to create a schedule',
                onPressed: hasInternet
                    ? () => context.push(Routes.stockScheduleCreate)
                    : null,
                icon: const Icon(Icons.add_rounded, size: 22),
                color: Colors.white,
                disabledColor: const Color(0xFF52525B),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ScheduleSurface extends StatelessWidget {
  const _ScheduleSurface({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFF101012),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 8, 16),
        child: child,
      ),
    ),
  );
}
