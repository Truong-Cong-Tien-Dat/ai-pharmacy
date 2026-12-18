/// Lịch sử đơn thuốc đã quét (mục 6.4).
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/prescription_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/widgets/customer_shell.dart';
import '../../../core/api/api_client.dart';

class PrescriptionHistoryScreen extends StatefulWidget {
  const PrescriptionHistoryScreen({super.key});

  @override
  State<PrescriptionHistoryScreen> createState() =>
      _PrescriptionHistoryScreenState();
}

class _PrescriptionHistoryScreenState
    extends State<PrescriptionHistoryScreen> {
  List<Prescription> _prescriptions = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final result =
          await context.read<PrescriptionProvider>().listPrescriptions();
      if (!mounted) return;
      setState(() {
        _prescriptions = result;
        _error = null;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _open(Prescription prescription) async {
    final provider = context.read<PrescriptionProvider>();
    await provider.openExisting(prescription.id);

    if (!mounted) return;

    // Đơn thất bại không có gì để xem lại -> đi tới màn hình scan.
    if (provider.stage == ScanStage.failed) {
      showError(
        context,
        provider.error ?? prescription.errorMessage ??
            'Không mở được kết quả đơn thuốc này',
      );
      provider.reset();
      return;
    }

    if (!mounted) return;
    await Navigator.of(context).pushNamed('/prescription/review');
  }

  @override
  Widget build(BuildContext context) {
    return CustomerShell(
      activeTab: CustomerTab.scan,
      title: 'Lịch sử đơn thuốc',
      showBack: true,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
          : _prescriptions.isEmpty
              ? EmptyState(
                  icon: Icons.document_scanner_outlined,
                  title: 'Chưa có đơn thuốc nào',
                  message: 'Quét đơn thuốc để xem lại kết quả tại đây.',
                  action: OutlinedButton.icon(
                    onPressed: () =>
                        Navigator.of(context).pushNamed('/prescription/scan'),
                    icon: const Icon(Icons.add_a_photo_rounded, size: 18),
                    label: const Text('Quét đơn thuốc'),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 960),
                      child: ListView.separated(
                        padding: AppTheme.pagePadding(context)
                            .copyWith(top: 28, bottom: 40),
                        itemCount: _prescriptions.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) => _PrescriptionCard(
                          prescription: _prescriptions[index],
                          onTap: () => _open(_prescriptions[index]),
                        ),
                      ),
                    ),
                  ),
                ),
    );
  }
}

class _PrescriptionCard extends StatelessWidget {
  const _PrescriptionCard({required this.prescription, required this.onTap});

  final Prescription prescription;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badge = switch (prescription.status) {
      'FAILED' => StatusBadge.error(prescription.statusLabel),
      'CONFIRMED' => StatusBadge.success(prescription.statusLabel),
      'PROCESSING' => StatusBadge.pending(prescription.statusLabel),
      _ => StatusBadge.neutral(prescription.statusLabel),
    };

    return Container(
      decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: Padding(
            padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.description_outlined,
                      size: 18, color: AppTheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    prescription.prescriptionNo.isEmpty
                        ? 'Đơn #${prescription.id}'
                        : prescription.prescriptionNo,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  badge,
                ],
              ),
              const SizedBox(height: 10),
              Text(
                formatDateTime(prescription.createdAt),
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),

              if (prescription.isFailed)
                Text(
                  prescription.errorMessage ?? 'Không nhận diện được thuốc',
                  style: const TextStyle(fontSize: 13.5, color: AppTheme.error),
                )
              else ...[
                Text(
                  '${prescription.items.length} thuốc • '
                  '${prescription.displayInStockCount}/${prescription.availableCount} có trong kho',
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppTheme.textBody,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  formatPrice(prescription.estimatedTotal),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryDark,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      ),
    );
  }
}
