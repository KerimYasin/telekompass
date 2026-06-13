// ─────────────────────────────────────────────────────────────────────────────
// login_screen.dart
// Kullanıcının e-posta ve şifresiyle uygulamaya giriş yaptığı ekran.
// Başarılı girişte MainNavigationScreen'e yönlendirir, hata durumunda
// SnackBar ile kullanıcıya mesaj gösterir.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/index.dart';
import '../../theme/index.dart';
import '../../utils/index.dart';
import '../../widgets/index.dart';
import '../../config/auth_config.dart';
import './register_screen.dart';
import '../navigation/main_navigation_screen.dart';

/// [LoginScreen] — Kullanıcı girişi için ana widget.
/// Riverpod [ConsumerStatefulWidget] kullandığından authService'i
/// state aracılığıyla dinleyebilir.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

/// [_LoginScreenState] — LoginScreen'in state sınıfı.
/// Form alanlarını ve giriş akışını (validasyon → API çağrısı → yönlendirme) yönetir.
class _LoginScreenState extends ConsumerState<LoginScreen> {
  // Form doğrulaması için global anahtar; hangi Form widget'ına ait olduğunu tanımlar.
  final _formKey = GlobalKey<FormState>();
  // E-posta metin alanı kontrolcüsü: kullanıcının girdiği e-postayı tutar.
  final _emailCtrl = TextEditingController();
  // Şifre metin alanı kontrolcüsü: kullanıcının girdiği şifreyi tutar.
  final _passwordCtrl = TextEditingController();
  // Kullanıcı giriş butonuna bastıktan sonra true olur;
  // böylece anlık validasyon (onUserInteraction) devreye girer.
  bool _submitted = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  /// [_login] — Giriş yapma işlemini yürüten async metot.
  /// 1. _submitted bayrağını true yaparak validasyonu etkinleştirir.
  /// 2. Form geçerli değilse işlemi durdurur.
  /// 3. authService üzerinden API'ye login isteği atar.
  /// 4. Başarılıysa uygulama içi navigasyon yığınını temizleyip ana ekrana geçer.
  /// 5. Başarısızsa hata mesajını SnackBar ile gösterir.
  Future<void> _login() async {
    setState(() => _submitted = true);
    if (!_formKey.currentState!.validate()) return;

    final authService = ref.read(authServiceProvider);
    final success = await authService.login(
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
    );

    if (!mounted) return;

    if (success) {
      _goToHome();
    } else {
      AppSnackBar.showError(
        context,
        authService.errorMessage ?? 'Giriş başarısız. Lütfen tekrar deneyin.',
      );
    }
  }

  Future<void> _loginWithGoogle() async {
    final authService = ref.read(authServiceProvider);
    final success = await authService.loginWithGoogle();

    if (!mounted) return;

    if (success) {
      _goToHome();
    } else if (authService.errorMessage != null) {
      AppSnackBar.showError(context, authService.errorMessage!);
    }
  }

  Future<void> _loginWithApple() async {
    final authService = ref.read(authServiceProvider);
    final success = await authService.loginWithApple();

    if (!mounted) return;

    if (success) {
      _goToHome();
    } else if (authService.errorMessage != null) {
      AppSnackBar.showError(context, authService.errorMessage!);
    }
  }

  void _goToHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authService = ref.watch(authServiceProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              // ── Üst dekor bandı ──────────────────────────────────────
              _HeaderBanner(),

              // ── Form alanı ───────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                child: Form(
                  key: _formKey,
                  autovalidateMode: _submitted
                      ? AutovalidateMode.onUserInteraction
                      : AutovalidateMode.disabled,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Giriş Yap',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Hesabınıza giriş yapın',
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // E-posta
                      AppTextFormField(
                        label: 'E-posta',
                        hintText: 'ornek@email.com',
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        validator: validateEmail,
                        prefixIcon: const Icon(Icons.email_outlined),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Şifre
                      AppTextFormField(
                        label: 'Şifre',
                        hintText: '••••••••',
                        controller: _passwordCtrl,
                        obscureText: true,
                        textInputAction: TextInputAction.done,
                        validator: validatePassword,
                        prefixIcon: const Icon(Icons.lock_outline),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Şifremi unuttum
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => AppSnackBar.showInfo(
                            context,
                            'Şifre sıfırlama yakında eklenecek',
                          ),
                          child: const Text('Şifreni mi unuttun?'),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Giriş butonu
                      AppButton(
                        label: 'Giriş Yap',
                        isLoading: authService.isLoading,
                        onPressed: _login,
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Ayraç
                      const _OrDivider(),
                      const SizedBox(height: AppSpacing.lg),

                      // Sosyal giriş butonları
                      Row(
                        children: [
                          Expanded(
                            child: _SocialLoginButton(
                              icon: Icons.g_mobiledata,
                              label: 'Google',
                              isLoading: authService.isLoading,
                              onPressed: authService.isLoading
                                  ? null
                                  : _loginWithGoogle,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _SocialLoginButton(
                              icon: Icons.apple,
                              label: 'Apple',
                              isLoading: authService.isLoading,
                              onPressed: authService.isLoading
                                  ? null
                                  : _loginWithApple,
                            ),
                          ),
                        ],
                      ),
                      if (kDebugMode &&
                          AuthConfig.missingAppleConfigMessage.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          AuthConfig.missingAppleConfigMessage,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xxl),

                      // Kayıt linki
                      Center(
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RegisterScreen(),
                            ),
                          ),
                          child: RichText(
                            text: TextSpan(
                              text: 'Hesabın yok mu?  ',
                              style: Theme.of(context).textTheme.bodyMedium,
                              children: [
                                TextSpan(
                                  text: 'Kaydol',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Üst dekor bandı (gradyan + logo + slogan)
// ─────────────────────────────────────────────────────────────────────────────

/// [_HeaderBanner] — Ekranın üst kısmındaki dekoratif banner widget'ı.
/// Gradyan arka plan üzerine uygulama logosu (SIM kart ikonu), adı ve
/// sloganını gösterir.
class _HeaderBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.xxl,
        horizontal: AppSpacing.lg,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.secondary, AppColors.primary],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(AppRadius.xl),
          bottomRight: Radius.circular(AppRadius.xl),
        ),
      ),
      child: Column(
        children: [
          const Icon(Icons.sim_card, size: 72, color: Colors.white),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Telekompass',
            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'En iyi telefon tarifeni keşfet',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white70,
                ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// "veya" ayraç
// ─────────────────────────────────────────────────────────────────────────────

/// [_OrDivider] — "veya" yazısını iki yatay çizgi arasına yerleştiren ayraç widget'ı.
/// Sosyal giriş butonlarından önce kullanılır.
class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            'veya',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textHint,
                ),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

/// [_SocialLoginButton] — Google / Apple giriş butonları için ortak stil.
class _SocialLoginButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  const _SocialLoginButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.onSurface,
        side: BorderSide(color: colorScheme.outline),
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.md,
          horizontal: AppSpacing.sm,
        ),
      ),
      child: isLoading
          ? SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colorScheme.primary,
              ),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
    );
  }
}
