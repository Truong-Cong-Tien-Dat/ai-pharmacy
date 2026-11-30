/// Màn hình tải/chụp ảnh đơn thuốc (mục 6.4).
///
/// Gồm: chọn nguồn ảnh, preview, gửi lên backend, loading AI.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../providers/prescription_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/customer_shell.dart';

class ScanPrescriptionScreen extends StatefulWidget {
  const ScanPrescriptionScreen({super.key});

  @override
  State<ScanPrescriptionScreen> createState() => _ScanPrescriptionScreenState();
}

class _ScanPrescriptionScreenState extends State<ScanPrescriptionScreen> {
  final _picker = ImagePicker();

  XFile? _selectedImage;
  Uint8List? _selectedBytes;
  bool _isScanning = false;

  @override
  void dispose() {
    // Chỉ xoá file tạm mà app tự tạo, không đụng file người dùng chọn từ thư viện.
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
      );

      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) showError(context, 'Ảnh đã chọn không có dữ liệu.');
        return;
      }
      if (!mounted) return;
      setState(() {
        _selectedImage = picked;
        _selectedBytes = bytes;
      });
    } on Exception catch (e) {
      if (!mounted) return;
      showError(context, 'Không mở được trình chọn ảnh: $e');
    }
  }

  Future<void> _startScan() async {
    final image = _selectedImage;
    final bytes = _selectedBytes;
    if (image == null || bytes == null) return;

    setState(() => _isScanning = true);

    final provider = context.read<PrescriptionProvider>();
    final ok = await provider.scanImage(bytes, image.name);

    if (!mounted) return;
    setState(() => _isScanning = false);

    if (ok) {
      Navigator.of(context).pushNamed('/prescription/review');
    }
    // Khi thất bại, provider đã giữ thông báo lỗi để hiển thị bên dưới.
  }

  void _showSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Chụp ảnh đơn thuốc'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Chọn ảnh từ thư viện'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _pickImage(ImageSource.gallery);
              },
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final error = context.watch<PrescriptionProvider>().error;

    return CustomerShell(
      activeTab: CustomerTab.scan,
      title: 'Quét đơn thuốc',
      showBottomNav: false,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: AppTheme.pagePadding(context).copyWith(top: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Quét đơn thuốc in máy',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium),
                            const SizedBox(height: 8),
                            const Text(
                              'Tải ảnh rõ nét để nhận diện thông tin thuốc. Bạn sẽ kiểm tra kết quả trước khi xác nhận.',
                              style:
                                  TextStyle(color: AppTheme.textSecondary),
                            ),
                            const SizedBox(height: 24),
                    _ImagePreview(
                      image: _selectedBytes,
                      onPick: _showSourceSheet,
                    ),
                    const SizedBox(height: 20),

                    if (error != null) ...[
                      _ErrorBanner(message: error),
                      const SizedBox(height: 16),
                    ],

                    const _TipsCard(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Thanh hành động cố định dưới màn hình.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: AppTheme.border)),
              ),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _selectedBytes == null || _isScanning
                          ? null
                          : _startScan,
                      icon: _isScanning
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.auto_awesome_rounded, size: 20),
                      label: Text(
                        _isScanning
                            ? 'AI đang đọc đơn thuốc...'
                            : 'Phân tích đơn thuốc',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImagePreview extends StatelessWidget {
  const _ImagePreview({required this.image, required this.onPick});

  final Uint8List? image;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    if (image == null) {
      return InkWell(
        onTap: onPick,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          height: 280,
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppTheme.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.add_a_photo_rounded,
                  size: 32,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Chụp hoặc chọn ảnh đơn thuốc in máy',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              const Text(
                'Nhấn vào đây để chọn ảnh',
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.memory(
            image!,
            height: 280,
            width: double.infinity,
            fit: BoxFit.contain,
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onPick,
          icon: const Icon(Icons.swap_horiz, size: 18),
          label: const Text('Đổi ảnh khác'),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: AppTheme.error, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _TipsCard extends StatelessWidget {
  const _TipsCard();

  @override
  Widget build(BuildContext context) {
    const tips = [
      'Chụp thẳng, đủ sáng, tránh đổ bóng',
      'Đơn thuốc nằm gọn trong khung hình',
      'Chỉ hỗ trợ chữ in máy; hãy chụp rõ toàn bộ tên thuốc và số lượng',
      'Có thể chụp cả phần số lượng ở cuối mỗi dòng',
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lightbulb_outline, size: 18, color: AppTheme.warning),
              const SizedBox(width: 8),
              const Text(
                'Mẹo để AI đọc tốt hơn',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...tips.map(
            (tip) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('  •  ', style: TextStyle(color: AppTheme.primary)),
                  Expanded(
                    child: Text(
                      tip,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
