import 'package:copramis_tool/app/core/services/navigation/app_router.dart';
import 'package:copramis_tool/app/core/services/storage/secure_storage_service.dart';
import 'package:copramis_tool/app/core/themes/app_colors.dart';
import 'package:copramis_tool/app/core/themes/app_theme.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/models/offline_operation.dart';
import 'package:copramis_tool/app/features/certification_offline_v2/repositories/certification_v2_sync_repository.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The certification-only workspace. Traceability continues to use its
/// existing routes, local tables and synchronization flows unchanged.
class CertificationWorkspacePage extends StatefulWidget {
  const CertificationWorkspacePage({super.key});

  @override
  State<CertificationWorkspacePage> createState() =>
      _CertificationWorkspacePageState();
}

class _CertificationWorkspacePageState
    extends State<CertificationWorkspacePage> {
  final _syncRepository = CertificationV2SyncRepository();
  final _storage = SecureStorageService();

  List<OfflineOperation> _operations = const [];
  String? _selectedOperationId;
  String? _error;
  bool _loading = true;
  bool _syncing = false;
  bool _readyOffline = false;

  OfflineOperation? get _selectedOperation {
    for (final operation in _operations) {
      if (operation.id == _selectedOperationId) return operation;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadOperations();
  }

  Future<void> _loadOperations() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final operations = await _syncRepository.loadOperations();
      final savedId = await _storage.getSelectedCertificationOperationId();
      final selectedId = operations.any((item) => item.id == savedId)
          ? savedId
          : operations.length == 1
              ? operations.single.id
              : null;
      if (!mounted) return;
      setState(() {
        _operations = operations;
        _selectedOperationId = selectedId;
      });
      if (selectedId != null) {
        final readyOffline = await _syncRepository.isOperationReady(selectedId);
        if (mounted) setState(() => _readyOffline = readyOffline);
      }
    } on CertificationV2SyncException catch (error) {
      debugPrint('[CertificationV2] Operation load failed: ${error.statusCode} ${error.body}');
      if (!mounted) return;
      setState(() => _error = _messageFor(error));
    } catch (error, stackTrace) {
      debugPrint('[CertificationV2] Operation load failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      setState(() => _error = 'Unable to load your offline operations.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectOperation(OfflineOperation operation) async {
    await _storage.saveSelectedCertificationOperationId(operation.id);
    final readyOffline = await _syncRepository.isOperationReady(operation.id);
    if (!mounted) return;
    setState(() {
      _selectedOperationId = operation.id;
      _readyOffline = readyOffline;
    });
  }

  Future<void> _syncSelectedOperation() async {
    final operation = _selectedOperation;
    if (operation == null) return;
    setState(() => _syncing = true);
    try {
      await _syncRepository.syncOperation(operation);
      if (!mounted) return;
      setState(() => _readyOffline = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Operation is ready for offline work.')),
      );
    } on CertificationV2SyncException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_messageFor(error))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Operation sync could not be completed.')),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  String _messageFor(CertificationV2SyncException error) {
    if (error.statusCode == 401 || error.statusCode == 403) {
      return 'Your account cannot access this offline operation.';
    }
    return 'Unable to load offline operations. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.backgroundWhite,
        elevation: 0,
        title: const Text(
          'Offline Registration',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh operations',
            onPressed: _loading ? null : _loadOperations,
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.textPrimary),
          ),
          IconButton(
            tooltip: 'Back to dashboard',
            onPressed: () => context.go(Routes.dashboard),
            icon: const Icon(Icons.dashboard_outlined, color: AppTheme.textPrimary),
          ),
        ],
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _ErrorState(message: _error!, onRetry: _loadOperations);
    if (_operations.isEmpty) return const _NoOperationsState();

    final selected = _selectedOperation;
    if (selected == null) {
      return _OperationPicker(
      operations: _operations,
      onSelected: _selectOperation,
    );
    }

    return RefreshIndicator(
      onRefresh: _loadOperations,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _SelectedOperationCard(
            operation: selected,
            readyOffline: _readyOffline,
            onSwitch: _operations.length > 1 ? _showOperationSwitcher : null,
          ),
          const SizedBox(height: 20),
          Text(
            selected.registrationType == OfflineRegistrationType.producer
                ? 'Producer registration'
                : 'Warehouse Owner registration',
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 20,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _readyOffline
                ? 'This operation is ready. New registrations will stay in this workspace.'
                : 'Sync this operation before starting registration.',
            style: const TextStyle(color: AppTheme.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _syncing ? null : _syncSelectedOperation,
            icon: _syncing
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : Icon(_readyOffline ? Icons.sync_rounded : Icons.download_rounded),
            label: Text(_readyOffline ? 'Sync latest changes' : 'Sync operation'),
          ),
          if (_readyOffline) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => context.push(
                Routes.certificationRegistrationSetup,
                extra: selected,
              ),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: Text(
                selected.registrationType == OfflineRegistrationType.producer
                    ? 'Register Producer'
                    : 'Register Warehouse Owner',
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showOperationSwitcher() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('Switch operation', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Drafts and uploads remain in their current operation.'),
            ),
            ..._operations.map((operation) => RadioListTile<String>(
              value: operation.id,
              groupValue: _selectedOperationId,
              title: Text(operation.name),
              subtitle: Text('${operation.code} • ${operation.registrationType == OfflineRegistrationType.producer ? 'Producer' : 'Warehouse Owner'}'),
              onChanged: (_) async {
                await _selectOperation(operation);
                if (sheetContext.mounted) Navigator.pop(sheetContext);
              },
            )),
          ],
        ),
      ),
    );
  }
}

class _OperationPicker extends StatelessWidget {
  const _OperationPicker({required this.operations, required this.onSelected});

  final List<OfflineOperation> operations;
  final ValueChanged<OfflineOperation> onSelected;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const Text('Choose an operation', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      const Text('Each operation keeps its own drafts, reference data and uploads.', style: TextStyle(color: AppTheme.textSecondary)),
      const SizedBox(height: 20),
      ...operations.map((operation) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: CircleAvatar(
              backgroundColor: AppColors.primary.withValues(alpha: .12),
              child: Icon(
                operation.registrationType == OfflineRegistrationType.producer
                    ? Icons.agriculture_outlined
                    : Icons.warehouse_outlined,
                color: AppColors.primary,
              ),
            ),
            title: Text(operation.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${operation.code} • ${operation.wardIds.length} permitted ward(s)'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => onSelected(operation),
          ),
        ),
      )),
    ],
  );
}

class _SelectedOperationCard extends StatelessWidget {
  const _SelectedOperationCard({
    required this.operation,
    required this.readyOffline,
    this.onSwitch,
  });

  final OfflineOperation operation;
  final bool readyOffline;
  final VoidCallback? onSwitch;

  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.primary.withValues(alpha: .06),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.work_outline_rounded, color: AppColors.primary),
            const SizedBox(width: 8),
            const Expanded(child: Text('Current operation', style: TextStyle(fontWeight: FontWeight.w600))),
            if (onSwitch != null) TextButton(onPressed: onSwitch, child: const Text('Switch')),
          ]),
          const SizedBox(height: 10),
          Text(operation.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('${operation.code} • ${operation.wardNames.isEmpty ? '${operation.wardIds.length} permitted wards' : operation.wardNames.join(', ')}'),
          const SizedBox(height: 10),
          _StatusPill(ready: readyOffline),
        ],
      ),
    ),
  );
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.ready});
  final bool ready;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: (ready ? AppColors.success : Colors.orange).withValues(alpha: .12),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      ready ? 'Ready offline' : 'Needs sync',
      style: TextStyle(color: ready ? AppColors.success : Colors.orange.shade800, fontWeight: FontWeight.w600),
    ),
  );
}

class _NoOperationsState extends StatelessWidget {
  const _NoOperationsState();

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.assignment_late_outlined, size: 54, color: AppTheme.textSecondary),
        SizedBox(height: 16),
        Text('No active offline operations', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        SizedBox(height: 8),
        Text('Your account can use the app, but no offline registration operation is assigned yet.', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.textSecondary, height: 1.4)),
      ]),
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.cloud_off_outlined, size: 54, color: AppTheme.textSecondary),
        const SizedBox(height: 16),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
      ]),
    ),
  );
}
