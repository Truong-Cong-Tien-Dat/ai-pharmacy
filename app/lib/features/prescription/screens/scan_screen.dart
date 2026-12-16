/// Màn hình tải/chụp ảnh đơn thuốc AI (Modern Soft Medical Blue Scanner).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/customer_shell.dart';
import '../providers/prescription_provider.dart';

class ScanPrescriptionScreen extends StatefulWidget {
  const ScanPrescriptionScreen({
    super.key,
    @visibleForTesting this.initialPreviewBytes,
    @visibleForTesting this.initialPreviewName,
  });

  final Uint8List? initialPreviewBytes;
  final String? initialPreviewName;

  @override
  State<ScanPrescriptionScreen> createState() => _ScanPrescriptionScreenState();
}

class _ScanPrescriptionScreenState extends State<ScanPrescriptionScreen>
    with TickerProviderStateMixin {
  final _picker = ImagePicker();

  XFile? _selectedImage;
  Uint8List? _selectedBytes;
  bool _isScanning = false;

  late final AnimationController _laserController;
  late final AnimationController _progressController;

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    );
    if (widget.initialPreviewBytes != null) {
      _selectedBytes = widget.initialPreviewBytes;
      _selectedImage = XFile.fromData(
        widget.initialPreviewBytes!,
        name: widget.initialPreviewName ?? 'preview.png',
      );
    }
  }

  @override
  void dispose() {
    _laserController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) showError(context, 'Ảnh đã chọn không có dữ liệu.');
        return;
      }
      if (!mounted) return;
      context.read<PrescriptionProvider>().reset();
      _progressController.value = 0;
      setState(() {
        _selectedImage = picked;
        _selectedBytes = bytes;
      });
    } on Exception catch (e) {
      if (!mounted) return;
      showError(context, 'Không mở được trình chọn ảnh: $e');
    }
  }

  void _clearImage() {
    if (_isScanning) return;
    _laserController.stop();
    _progressController.value = 0;
    context.read<PrescriptionProvider>().reset();
    setState(() {
      _selectedImage = null;
      _selectedBytes = null;
    });
  }

  Future<void> _startScan() async {
    final image = _selectedImage;
    final bytes = _selectedBytes;
    if (image == null || bytes == null || _isScanning) return;

    setState(() => _isScanning = true);
    _laserController.repeat(reverse: true);
    _progressController.value = 0;
    _progressController.animateTo(
      0.92,
      duration: const Duration(milliseconds: 5200),
      curve: Curves.easeOutCubic,
    );

    final provider = context.read<PrescriptionProvider>();
    final ok = await provider.scanImage(bytes, image.name);

    if (!mounted) return;
    if (ok) {
      await _progressController.animateTo(
        1.0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
      if (!mounted) return;
      _laserController.stop();
      setState(() => _isScanning = false);
      Navigator.of(context).pushNamed('/prescription/review');
      return;
    }

    _laserController.stop();
    _progressController.value = 0;
    setState(() => _isScanning = false);
  }

  void _showSourceSheet() {
    if (_isScanning) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppTheme.primaryLight,
                child: Icon(
                  Icons.photo_camera_rounded,
                  color: AppTheme.primary,
                ),
              ),
              title: const Text(
                'Chụp ảnh đơn thuốc',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppTheme.primaryLight,
                child: Icon(
                  Icons.photo_library_rounded,
                  color: AppTheme.primary,
                ),
              ),
              title: const Text(
                'Chọn ảnh từ thư viện',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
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
    final provider = context.watch<PrescriptionProvider>();
    final error = provider.error;
    final scanning = _isScanning || provider.stage == ScanStage.uploading;
    if (scanning && !_laserController.isAnimating) {
      _laserController.repeat(reverse: true);
    }

    return CustomerShell(
      activeTab: CustomerTab.scan,
      title: 'Quét đơn thuốc AI',
      showBottomNav: false,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: AppTheme.pagePadding(context).copyWith(
                  top: 24,
                  bottom: 24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 780),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quét đơn thuốc in máy AI',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 20),

                        if (_selectedBytes == null)
                          _EmptyPickerBox(onPick: _showSourceSheet)
                        else ...[
                          _ScannerViewport(
                            image: _selectedBytes!,
                            isScanning: scanning,
                            laserAnimation: _laserController,
                          ),
                          const SizedBox(height: 18),
                          _ScannerControlRow(
                            isScanning: scanning,
                            progressAnimation: _progressController,
                            onChangeImage: _showSourceSheet,
                            onClearImage: _clearImage,
                          ),
                        ],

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
              ),
            ),

            // Thanh hành động cố định dưới màn hình.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: AppTheme.border.withValues(alpha: 0.85)),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.textPrimary.withValues(alpha: 0.05),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed:
                          _selectedBytes == null || scanning ? null : _startScan,
                      style: FilledButton.styleFrom(
                        shape: const StadiumBorder(),
                        minimumSize: const Size(0, 50),
                      ),
                      icon: scanning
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
                        scanning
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

class _EmptyPickerBox extends StatelessWidget {
  const _EmptyPickerBox({required this.onPick});

  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRoundedRectPainter(
        color: const Color(0xFF93C5FD),
        radius: 24,
        strokeWidth: 1.8,
        dashLength: 8,
        gapLength: 6,
      ),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onPick,
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            width: double.infinity,
            height: 290,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [AppTheme.primary, AppTheme.secondary],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: AppTheme.primaryGlow,
                      ),
                      child: const Icon(
                        Icons.add_a_photo_rounded,
                        size: 28,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Chụp hoặc chọn ảnh đơn thuốc in máy',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Hỗ trợ JPG, PNG · Nhấn vào đây để tải ảnh lên',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScannerViewport extends StatelessWidget {
  const _ScannerViewport({
    required this.image,
    required this.isScanning,
    required this.laserAnimation,
  });

  final Uint8List image;
  final bool isScanning;
  final Animation<double> laserAnimation;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 320,
      padding: const EdgeInsets.all(10),
      decoration: AppTheme.softCardDecoration(radius: 24),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surfaceTint,
          borderRadius: BorderRadius.circular(18),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(
                  image,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          if (isScanning)
            AnimatedBuilder(
              animation: laserAnimation,
              builder: (context, _) {
                final t = laserAnimation.value;
                return LayoutBuilder(
                  builder: (context, box) {
                    const pad = 16.0;
                    final travel = (box.maxHeight - pad * 2).clamp(1.0, 2000.0);
                    final y = pad + travel * t;
                    final beamHeight = 64.0;
                    final goingDown =
                        laserAnimation.status != AnimationStatus.reverse;
                    final beamTop = goingDown
                        ? (y - beamHeight).clamp(pad, box.maxHeight - pad)
                        : y;
                    final effectiveBeamHeight = goingDown
                        ? (y - beamTop).clamp(0.0, beamHeight)
                        : ((y + beamHeight).clamp(pad, box.maxHeight - pad) - y)
                            .clamp(0.0, beamHeight);

                    return Stack(
                      children: [
                        if (effectiveBeamHeight > 1)
                          Positioned(
                            left: 18,
                            right: 18,
                            top: beamTop,
                            height: effectiveBeamHeight,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: goingDown
                                        ? Alignment.topCenter
                                        : Alignment.bottomCenter,
                                    end: goingDown
                                        ? Alignment.bottomCenter
                                        : Alignment.topCenter,
                                    colors: [
                                      AppTheme.secondary.withValues(alpha: 0.0),
                                      AppTheme.primary.withValues(alpha: 0.24),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          left: 16,
                          right: 16,
                          top: y - 1.5,
                          child: IgnorePointer(
                            child: Container(
                              height: 3,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    AppTheme.secondary,
                                    AppTheme.primary,
                                    AppTheme.skyLight,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: [
                                  BoxShadow(
                                    color:
                                        AppTheme.primary.withValues(alpha: 0.65),
                                    blurRadius: 12,
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _CornerBracketsPainter(
                  color: isScanning ? AppTheme.secondary : AppTheme.primary,
                  strokeWidth: 3.5,
                  bracketLength: 28,
                  inset: 14,
                  cornerRadius: 12,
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

class _ScannerControlRow extends StatelessWidget {
  const _ScannerControlRow({
    required this.isScanning,
    required this.progressAnimation,
    required this.onChangeImage,
    required this.onClearImage,
  });

  final bool isScanning;
  final Animation<double> progressAnimation;
  final VoidCallback onChangeImage;
  final VoidCallback onClearImage;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusLg),
      child: Column(
        children: [
          Text(
            isScanning
                ? 'Đang phân tích đơn thuốc bằng YOLOv8n & VietOCR...'
                : 'Ảnh đơn thuốc đã sẵn sàng trong khung ngắm AI',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: isScanning ? AppTheme.primaryDark : AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _CircleToolButton(
                icon: Icons.swap_horiz_rounded,
                tooltip: 'Chọn ảnh khác',
                enabled: !isScanning,
                onTap: onChangeImage,
              ),
              const SizedBox(width: 24),
              if (isScanning)
                AnimatedBuilder(
                  animation: progressAnimation,
                  builder: (context, _) {
                    final pct =
                        (progressAnimation.value * 100).round().clamp(0, 100);
                    return SizedBox(
                      width: 82,
                      height: 82,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 76,
                            height: 76,
                            child: CircularProgressIndicator(
                              value: math.max(0.04, progressAnimation.value),
                              strokeWidth: 6,
                              backgroundColor: AppTheme.primaryLight,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                AppTheme.primary,
                              ),
                              strokeCap: StrokeCap.round,
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$pct%',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.primaryDark,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                )
              else
                Container(
                  width: 74,
                  height: 74,
                  decoration: const BoxDecoration(
                    color: AppTheme.primaryLight,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.document_scanner_rounded,
                    size: 32,
                    color: AppTheme.primary,
                  ),
                ),
              const SizedBox(width: 24),
              _CircleToolButton(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Xóa ảnh',
                enabled: !isScanning,
                destructive: true,
                onTap: onClearImage,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CircleToolButton extends StatelessWidget {
  const _CircleToolButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = !enabled
        ? AppTheme.textSecondary.withValues(alpha: 0.4)
        : destructive
            ? AppTheme.error
            : AppTheme.primaryDark;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: destructive && enabled
            ? AppTheme.error.withValues(alpha: 0.08)
            : AppTheme.surfaceTint,
        shape: CircleBorder(
          side: BorderSide(color: AppTheme.border.withValues(alpha: 0.85)),
        ),
        child: InkWell(
          onTap: enabled ? onTap : null,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon, size: 22, color: color),
          ),
        ),
      ),
    );
  }
}

class _DashedRoundedRectPainter extends CustomPainter {
  _DashedRoundedRectPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
    required this.dashLength,
    required this.gapLength,
  });

  final Color color;
  final double radius;
  final double strokeWidth;
  final double dashLength;
  final double gapLength;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset(strokeWidth / 2, strokeWidth / 2) &
          Size(size.width - strokeWidth, size.height - strokeWidth),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedRectPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth;
}

class _CornerBracketsPainter extends CustomPainter {
  _CornerBracketsPainter({
    required this.color,
    required this.strokeWidth,
    required this.bracketLength,
    required this.inset,
    required this.cornerRadius,
  });

  final Color color;
  final double strokeWidth;
  final double bracketLength;
  final double inset;
  final double cornerRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final left = inset;
    final top = inset;
    final right = size.width - inset;
    final bottom = size.height - inset;
    final r = cornerRadius;
    final len = bracketLength;

    final path = Path()
      // Góc trên trái
      ..moveTo(left, top + len)
      ..lineTo(left, top + r)
      ..quadraticBezierTo(left, top, left + r, top)
      ..lineTo(left + len, top)
      // Góc trên phải
      ..moveTo(right - len, top)
      ..lineTo(right - r, top)
      ..quadraticBezierTo(right, top, right, top + r)
      ..lineTo(right, top + len)
      // Góc dưới phải
      ..moveTo(right, bottom - len)
      ..lineTo(right, bottom - r)
      ..quadraticBezierTo(right, bottom, right - r, bottom)
      ..lineTo(right - len, bottom)
      // Góc dưới trái
      ..moveTo(left + len, bottom)
      ..lineTo(left + r, bottom)
      ..quadraticBezierTo(left, bottom, left, bottom - r)
      ..lineTo(left, bottom - len);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerBracketsPainter old) =>
      old.color != color || old.strokeWidth != strokeWidth;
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
        borderRadius: BorderRadius.circular(14),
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
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.textBody,
                height: 1.45,
              ),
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
      'Chụp thẳng, đủ sáng, tránh đổ bóng lên chữ',
      'Đặt đơn thuốc nằm gọn trong khung hình ngắm',
      'Hỗ trợ đơn in máy; hãy chụp rõ tên thuốc và số lượng',
      'Kiểm tra phần cột số lượng ở cuối mỗi dòng thuốc',
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.softCardDecoration(radius: AppTheme.radiusMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                size: 20,
                color: AppTheme.warning,
              ),
              SizedBox(width: 8),
              Text(
                'Mẹo để AI đọc tốt hơn',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...tips.map(
            (tip) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '•  ',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      tip,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppTheme.textBody,
                        height: 1.45,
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
