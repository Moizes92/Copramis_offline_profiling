import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:material_ui/material_ui.dart';

class DashboardFab extends StatelessWidget {
  const DashboardFab({
    required this.operation,
    required this.certificationReady,
    required this.openingRegistration,
    required this.onShowOperationSync,
    required this.onOpenRegistration,
    super.key,
  });

  final OfflineOperation? operation;
  final bool certificationReady;
  final bool openingRegistration;
  final VoidCallback onShowOperationSync;
  final ValueChanged<OfflineOperation> onOpenRegistration;

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
    onPressed: openingRegistration
        ? null
        : certificationReady && operation != null
        ? () => onOpenRegistration(operation!)
        : onShowOperationSync,
    backgroundColor: AppTheme.primary,
    icon: openingRegistration
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              color: Colors.white,
              strokeWidth: 2,
            ),
          )
        : Icon(
            certificationReady
                ? Icons.person_add_alt_1_outlined
                : Icons.sync_rounded,
            color: Colors.white,
          ),
    label: Text(
      openingRegistration
          ? 'Opening…'
          : !certificationReady
          ? 'Sync operation'
          : operation?.registrationType ==
                OfflineRegistrationType.warehouseOwner
          ? 'Register Warehouse Owner'
          : 'Register Producer',
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
    ),
  );
}
