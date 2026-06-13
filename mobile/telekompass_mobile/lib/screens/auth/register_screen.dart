// ─────────────────────────────────────────────────────────────────────────────
// register_screen.dart
// Kullanıcının yeni hesap oluşturduğu ekran.
// Ad-soyad, e-posta ve şifre alanlarını doğrular; API kaydı başarılı olursa
// MainNavigationScreen'e yönlendirir. Şifre gücü göstergesi ve gereksinim
// kontrol listesi ile kullanıcıyı yönlendirir.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/index.dart';
import '../../theme/index.dart';
import '../../utils/index.dart';
import '../../widgets/index.dart';
import '../navigation/main_navigation_screen.dart';

/// [RegisterScreen] — Yeni kullanıcı kaydı için ana widget.
/// Riverpod [ConsumerStatefulWidget] tabanlıdır; authService'i izler.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

/// [_RegisterScreenState] — RegisterScreen'in state sınıfı.
/// Tüm form kontrolcülerini, şifre gücü skorunu ve kayıt akışını yönetir.
class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  // Form doğrulaması için global anahtar.
  final _formKey = GlobalKey<FormState>();
  // Ad-soyad kontrolcüsü.
  final _nameCtrl = TextEditingController();
  // E-posta kontrolcüsü.
  final _emailCtrl = TextEditingController();
  // Şifre kontrolcüsü; değiştiğinde güç skoru güncellenir.
  final _passwordCtrl = TextEditingController();
  // Şifre onay kontrolcüsü: şifre ile eşleşip eşleşmediği kontrol edilir.
  final _confirmCtrl = TextEditingController();
  // Kullanıcı kayıt butonuna bastıktan sonra true olur (anlık validasyon için).
  bool _submitted = false;
  // Şifrenin güç skoru (0-4 arası): _PasswordStrengthBar'a aktarılır.
  int _passwordStrength = 0;

  @override
  void initState() {
    super.initState();
    // Şifre alanı her değiştiğinde güç hesabını tetikle.
    _passwordCtrl.addListener(_updateStrength);
  }

  /// Şifrenin mevcut metnini analiz ederek güç skorunu (0-4) günceller.
  /// Skor değişmediyse gereksiz setState çağrısından kaçınılır.
  void _updateStrength() {
    final score = passwordStrengthScore(_passwordCtrl.text);
    if (score != _passwordStrength) {
      setState(() => _passwordStrength = score);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  /// [_register] — Kayıt işlemini yürüten async metot.
  /// 1. Formu doğrular; geçersizse durur.
  /// 2. authService.register() ile API'ye kayıt isteği gönderir.
  /// 3. Başarılıysa navigasyon yığınını temizleyip ana ekrana geçer.
  /// 4. Başarısızsa SnackBar ile hata gösterir.
  Future<void> _register() async {
    setState(() => _submitted = true);
    if (!_formKey.currentState!.validate()) return;

    final authService = ref.read(authServiceProvider);
    final success = await authService.register(
      email: _emailCtrl.text.trim(),
      password: _passwordCtrl.text,
      fullName: _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : null,
    );

    if (!mounted) return;

    if (success) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
        (_) => false,
      );
    } else {
      AppSnackBar.showError(
        context,
        authService.errorMessage ?? 'Kayıt başarısız. Lütfen tekrar deneyin.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = ref.watch(authServiceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hesap Oluştur'),
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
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
                // Başlık
                Text(
                  'Yeni Hesap Oluştur',
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Hızlı kayıt ol, tarifeni bul.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Ad Soyad
                AppTextFormField(
                  label: 'Ad Soyad',
                  hintText: 'Adınız Soyadınız',
                  controller: _nameCtrl,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  validator: validateName,
                  prefixIcon: const Icon(Icons.person_outline),
                ),
                const SizedBox(height: AppSpacing.lg),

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

                // Şifre + güç göstergesi
                AppTextFormField(
                  label: 'Şifre',
                  hintText: '••••••••',
                  controller: _passwordCtrl,
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                  validator: validatePassword,
                  prefixIcon: const Icon(Icons.lock_outline),
                ),
                const SizedBox(height: AppSpacing.sm),
                _PasswordStrengthBar(score: _passwordStrength),
                const SizedBox(height: AppSpacing.lg),

                // Şifre onay
                AppTextFormField(
                  label: 'Şifreyi Onayla',
                  hintText: '••••••••',
                  controller: _confirmCtrl,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  validator: (v) =>
                      validatePasswordConfirmation(v, _passwordCtrl.text),
                  prefixIcon: const Icon(Icons.lock_outline),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Şifre gereksinimleri kutusu
                _PasswordRequirements(password: _passwordCtrl.text),
                const SizedBox(height: AppSpacing.xl),

                // Kayıt butonu
                AppButton(
                  label: 'Hesap Oluştur',
                  isLoading: authService.isLoading,
                  onPressed: _register,
                ),
                const SizedBox(height: AppSpacing.xl),

                // Giriş yap linki
                Center(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: RichText(
                      text: TextSpan(
                        text: 'Zaten hesabın var mı?  ',
                        style: Theme.of(context).textTheme.bodyMedium,
                        children: [
                          TextSpan(
                            text: 'Giriş Yap',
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
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Şifre gücü çubuk göstergesi
// ─────────────────────────────────────────────────────────────────────────────

/// [_PasswordStrengthBar] — Şifre gücünü görsel olarak gösteren çubuk widget'ı.
/// [score] 0 ise hiçbir şey gösterilmez; 1-4 arası renkli dolgulı segment sayısı artar.
/// Her segment rengi güce göre değişir: kırmızı(çok zayıf) → sarı → mavi → yeşil.
class _PasswordStrengthBar extends StatelessWidget {
  final int score; // 0–4

  const _PasswordStrengthBar({required this.score});

  static const _labels = ['', 'Çok zayıf', 'Zayıf', 'Orta', 'Güçlü'];
  static const _colors = [
    Colors.transparent,
    AppColors.error,
    AppColors.warning,
    AppColors.accent,
    AppColors.success,
  ];

  @override
  Widget build(BuildContext context) {
    if (score == 0) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(4, (i) {
            final filled = i < score;
            return Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 4,
                margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
                decoration: BoxDecoration(
                  color: filled
                      ? _colors[score.clamp(1, 4)]
                      : AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 4),
        Text(
          _labels[score.clamp(0, 4)],
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: _colors[score.clamp(1, 4)],
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Şifre gereksinimleri kontrol listesi (reaktif)
// ─────────────────────────────────────────────────────────────────────────────

/// [_PasswordRequirements] — Şifrenin karşılaması gereken koşulları reaktif
/// olarak listeleyen bilgi kutusu.
/// Şifre yazıldıkça her koşul için tik/daire ikonu güncellenir.
class _PasswordRequirements extends StatelessWidget {
  final String password;

  const _PasswordRequirements({required this.password});

  @override
  Widget build(BuildContext context) {
    final reqs = [
      _Req('En az 8 karakter', password.length >= 8),
      _Req('En az 1 büyük harf (A–Z)',
          password.contains(RegExp(r'[A-Z]'))),
      _Req('En az 1 küçük harf (a–z)',
          password.contains(RegExp(r'[a-z]'))),
      _Req('En az 1 rakam (0–9)',
          password.contains(RegExp(r'[0-9]'))),
    ];

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Şifre gereksinimleri',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ...reqs.map((r) => _ReqRow(req: r)),
        ],
      ),
    );
  }
}

/// [_Req] — Tek bir şifre gereksinimini temsil eden veri sınıfı.
/// [label]: gereksinim açıklaması, [met]: koşulun karşılanıp karşılanmadığı.
class _Req {
  final String label;
  final bool met;

  const _Req(this.label, this.met);
}

/// [_ReqRow] — Bir [_Req] nesnesini ikonu ve metniyle birlikte
/// tek satırda görüntüleyen widget. Koşul karşılandığında ikon
/// ve metin rengi yeşile döner (AnimatedSwitcher ile akıcı geçiş).
class _ReqRow extends StatelessWidget {
  final _Req req;

  const _ReqRow({required this.req});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Icon(
              req.met ? Icons.check_circle : Icons.radio_button_unchecked,
              key: ValueKey(req.met),
              size: 16,
              color: req.met ? AppColors.success : AppColors.textHint,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            req.label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: req.met ? AppColors.textPrimary : AppColors.textHint,
                ),
          ),
        ],
      ),
    );
  }
}
