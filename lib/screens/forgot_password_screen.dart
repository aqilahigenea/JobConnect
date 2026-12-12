import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import '../theme/app_text_styles.dart';
import '../utils/validators.dart';
import '../widgets/app_text_field.dart';
import '../widgets/primary_button.dart';

/// Halaman Lupa Kata Sandi yang terintegrasi dengan [LoginScreen].
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  bool _submitted = false;
  bool _isLoading = false;
  bool _isSent = false;
  String? _emailError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialEmail?.trim() ?? '';
    if (initial.isNotEmpty) {
      _emailController.text = initial;
    }
    _emailController.addListener(_onEmailChanged);
  }

  @override
  void dispose() {
    _emailController.removeListener(_onEmailChanged);
    _emailController.dispose();
    super.dispose();
  }

  void _onEmailChanged() {
    if (!_submitted) return;
    setState(() {
      _emailError = Validators.email(_emailController.text);
    });
  }

  Future<void> _onSubmit() async {
    final error = Validators.email(_emailController.text);
    setState(() {
      _submitted = true;
      _emailError = error;
    });
    if (error != null || _isLoading) return;

    setState(() => _isLoading = true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;

    setState(() {
      _isLoading = false;
      _isSent = true;
    });
  }

  void _backToLogin() {
    Navigator.pop(context, _emailController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xxl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  const SizedBox(height: AppSpacing.xl),
                  _buildCard(),
                  const SizedBox(height: AppSpacing.xl),
                  _buildBackLink(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.badgeBlueBg,
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: const [
              BoxShadow(
                color: AppColors.logoAura,
                blurRadius: 16,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(
            Icons.lock_reset_rounded,
            size: 32,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Lupa Kata Sandi?',
          textAlign: TextAlign.center,
          style: AppTextStyles.heading,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Masukkan email mahasiswa yang terdaftar untuk menerima tautan pengaturan ulang kata sandi.',
          textAlign: TextAlign.center,
          style: AppTextStyles.subtitle,
        ),
      ],
    );
  }

  Widget _buildCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D111C2D),
            blurRadius: 6,
            offset: Offset(0, 4),
            spreadRadius: -1,
          ),
          BoxShadow(
            color: Color(0x0D111C2D),
            blurRadius: 4,
            offset: Offset(0, 2),
            spreadRadius: -2,
          ),
        ],
      ),
      child: _isSent ? _buildSuccessContent() : _buildFormContent(),
    );
  }

  Widget _buildFormContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.inputFill,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Tautan reset akan dikirimkan ke alamat email kampus Anda.',
                  style: AppTextStyles.notice,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(
          label: 'Email Mahasiswa',
          hint: 'nama@unand.ac.id',
          icon: Icons.email_outlined,
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          errorText: _emailError,
        ),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: _isLoading ? 'Mengirim...' : 'Kirim Tautan Reset',
          trailingIcon: _isLoading ? null : Icons.send_rounded,
          onPressed: _isLoading ? null : _onSubmit,
        ),
      ],
    );
  }

  Widget _buildSuccessContent() {
    final email = _emailController.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.badgeTealBg.withValues(alpha: 0.45),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.mark_email_read_outlined,
              size: 28,
              color: AppColors.badgeTealText,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Tautan Reset Terkirim',
          textAlign: TextAlign.center,
          style: AppTextStyles.heading.copyWith(fontSize: 20),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Kami telah mengirimkan instruksi pengaturan ulang kata sandi ke $email. Periksa kotak masuk atau folder spam Anda.',
          textAlign: TextAlign.center,
          style: AppTextStyles.subtitle,
        ),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: 'Kembali ke Masuk',
          trailingIcon: Icons.arrow_forward,
          onPressed: _backToLogin,
        ),
        const SizedBox(height: AppSpacing.md),
        TextButton(
          onPressed: () {
            setState(() => _isSent = false);
          },
          child: Text(
            'Gunakan email lain',
            style: AppTextStyles.footerLink,
          ),
        ),
      ],
    );
  }

  Widget _buildBackLink() {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Ingat kata sandi Anda? ', style: AppTextStyles.footer),
        GestureDetector(
          onTap: _backToLogin,
          child: Text('Masuk sekarang', style: AppTextStyles.footerLink),
        ),
      ],
    );
  }
}
