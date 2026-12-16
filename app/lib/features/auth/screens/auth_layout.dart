import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/common_widgets.dart';

/// Shared V5 authentication canvas. Illustrative copy is deliberately neutral.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: MedicalPageBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: desktop ? 32 : 16,
                vertical: desktop ? 48 : 28,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: desktop ? 1180 : 480),
                child: Column(
                  children: [
                    if (!desktop) ...[
                      const _Brand(size: 64),
                      const SizedBox(height: 32),
                    ],
                    Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppTheme.cardBorder),
                        boxShadow: AppTheme.softShadow,
                      ),
                      child: desktop
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Expanded(child: _StoryPanel()),
                                Expanded(child: _formPanel(desktop: true)),
                              ],
                            )
                          : _formPanel(desktop: false),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _formPanel({required bool desktop}) => Padding(
    padding: EdgeInsets.all(desktop ? 48 : 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (desktop) ...[
          const _Brand(size: 36),
          const SizedBox(height: 32),
        ],
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(subtitle,
            style: const TextStyle(
                color: AppTheme.textSecondary, fontSize: 14, height: 1.45)),
        const SizedBox(height: 28),
        child,
      ],
    ),
  );
}

class _Brand extends StatelessWidget {
  const _Brand({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: size > 40
        ? MainAxisAlignment.center
        : MainAxisAlignment.start,
    children: [
      Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppTheme.primaryDark,
          borderRadius: BorderRadius.circular(size * 0.27),
        ),
        child: Icon(Icons.medical_services_outlined,
            color: Colors.white, size: size * 0.55),
      ),
      const SizedBox(width: 12),
      Text('AI Pharmacy',
          style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: size > 40 ? 23 : 18,
              fontWeight: FontWeight.w700)),
    ],
  );
}

class _StoryPanel extends StatelessWidget {
  const _StoryPanel();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(44),
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppTheme.primaryLight, Color(0xFFE0F2FE)],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'TRA CỨU THUỐC VÀ ĐƠN IN MÁY',
          style: TextStyle(
              color: AppTheme.primaryDark,
              fontSize: 11,
              letterSpacing: 1,
              fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 32),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 250,
            width: double.infinity,
            child: Transform.scale(
              scale: 1.14,
              child: Image.asset('assets/images/home_hero_desktop.jpg',
                  fit: BoxFit.cover),
            ),
          ),
        ),
        const SizedBox(height: 32),
        const Text(
          'Thông tin rõ ràng cho mỗi lựa chọn',
          style: TextStyle(
              fontSize: 24,
              height: 1.25,
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        const Text(
          'Tìm sản phẩm, xem điều kiện mua trực tuyến và tự kiểm tra kết quả nhận diện đơn thuốc in máy.',
          style: TextStyle(
              color: AppTheme.textSecondary, fontSize: 14, height: 1.5),
        ),
      ],
    ),
  );
}
