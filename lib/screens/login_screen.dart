import 'package:flutter/material.dart';

import '../data/user_session.dart';
import '../routes/app_routes.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';
import '../theme/app_text_styles.dart';
import '../utils/validators.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_tab_switcher.dart';
import '../widgets/login_header.dart';
import '../widgets/primary_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // (1) key untuk Form + controller
  final _formKey = GlobalKey<FormState>();
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _submitted = false; // true setelah tombol Masuk pernah ditekan
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Setelah pernah submit, validasi ulang setiap kali pengguna mengetik
    _idController.addListener(_revalidate);
    _passwordController.addListener(_revalidate);
  }

  void _revalidate() {
    if (_submitted) _formKey.currentState?.validate();
  }

  // (2) buang controller saat layar ditutup
  @override
  void dispose() {
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // (3) dijalankan saat tombol Masuk ditekan
  Future<void> _onLoginPressed() async {
    _submitted = true;
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid || _isLoading) return;

    final identifier = _idController.text.trim();
    final password = _passwordController.text;

    // Semua login lewat JobConnect API. Login dengan NIM (sesi lokal) dihapus.
    if (!identifier.contains('@')) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text(
              'Masuk menggunakan email institusi, contoh: nama@student.unand.ac.id',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final result = await ApiService().login(
        email: identifier,
        password: password,
      );
      if (!mounted) return;

      final token = result['token']?.toString() ?? '';
      final user = result['user'] as Map<String, dynamic>?;
      UserSession().setAuthSession(
        token: token,
        email: user?['email']?.toString() ?? identifier,
        name: user?['nama']?.toString(),
        apiUserId: user?['id'] is int
            ? user!['id'] as int
            : int.tryParse(user?['id']?.toString() ?? ''),
      );

      Navigator.pushReplacementNamed(context, AppRoutes.home);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: AppColors.error,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _goToRegister() {
    Navigator.pushReplacementNamed(context, AppRoutes.register);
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
              constraints: const BoxConstraints(maxWidth: AppSizes.maxContentWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LoginHeader(),
                  const SizedBox(height: AppSpacing.xl),
                  AuthTabSwitcher(
                    labels: const ['Masuk', 'Daftar'],
                    selectedIndex: 0,
                    onChanged: (index) {
                      if (index == 1) _goToRegister();
                    },
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  _buildFormCard(),
                  const SizedBox(height: AppSpacing.xxl),
                  _buildRegisterLink(),
                  const SizedBox(height: AppSpacing.xl),
                  Text(
                    'DIDUKUNG JARINGAN 120+ MITRA KAMPUS',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.ribbon,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormCard() {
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
      // (4) Form membungkus Column yang berisi field
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildNotice(),
            const SizedBox(height: AppSpacing.lg),
            _ValidatedField(
              validator: () {
                final value = _idController.text.trim();

                final emptyError = Validators.requiredField(
                  value,
                  fieldName: 'Email/NIM',
                );
                if (emptyError != null) return emptyError;

                final isNim = RegExp(r'^\d+$').hasMatch(value);
                if (isNim) {
                  if (value.length < 8) {
                    return 'NIM minimal 8 digit angka';
                  }
                  return null;
                }

                final isGmailOrCampus = RegExp(
                  r'^[\w\.-]+@(gmail\.com|[\w\.-]+\.ac\.id)$',
                  caseSensitive: false,
                ).hasMatch(value);

                if (!isGmailOrCampus) {
                  return 'Gunakan email @gmail.com atau email mahasiswa (.ac.id)';
                }

                return null;
              },
              child: AppTextField(
                label: 'Email Mahasiswa / NIM',
                hint: 'contoh: nama@gmail.com, nama@mahasiswa.ac.id, atau NIM',
                icon: Icons.badge_outlined,
                controller: _idController,
                keyboardType: TextInputType.emailAddress,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            _ValidatedField(
              validator: () => Validators.password(_passwordController.text),
              child: AppTextField(
                label: 'Kata Sandi',
                hint: 'Masukkan kata sandi akun',
                icon: Icons.lock_outline,
                controller: _passwordController,
                obscureText: _obscurePassword,
                suffix: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            _buildUtilityRow(),
            const SizedBox(height: AppSpacing.lg),
            // (6) tombol memanggil _onLoginPressed
            PrimaryButton(
              label: _isLoading ? 'Memproses...' : 'Masuk',
              trailingIcon: _isLoading ? null : Icons.arrow_forward,
              onPressed: _isLoading ? null : _onLoginPressed,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotice() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        children: [
          const Icon(Icons.school, size: 18, color: AppColors.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Akses terverifikasi untuk mahasiswa & alumni baru.',
              style: AppTextStyles.notice,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUtilityRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: Checkbox(
                value: _rememberMe,
                onChanged: (value) =>
                    setState(() => _rememberMe = value ?? false),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                activeColor: AppColors.primaryButton,
                side: const BorderSide(color: AppColors.checkboxBorder),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text('Ingat Saya', style: AppTextStyles.checkboxLabel),
          ],
        ),
        GestureDetector(
          onTap: () {},
          child: Text('Lupa Kata Sandi?', style: AppTextStyles.link),
        ),
      ],
    );
  }

  Widget _buildRegisterLink() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('Belum punya akun? ', style: AppTextStyles.footer),
        GestureDetector(
          onTap: _goToRegister,
          child: Text('Daftar sekarang', style: AppTextStyles.footerLink),
        ),
      ],
    );
  }
}

/// Pembungkus validasi: menampilkan widget aslinya (tampilan tidak berubah),
/// lalu pesan error di bawahnya jika validator mengembalikan teks.
class _ValidatedField extends StatelessWidget {
  final Widget child;
  final String? Function() validator;

  const _ValidatedField({required this.child, required this.validator});

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      validator: (_) => validator(),
      builder: (field) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            child,
            if (field.hasError)
              Padding(
                padding: const EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  field.errorText!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}