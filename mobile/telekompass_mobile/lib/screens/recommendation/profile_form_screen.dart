// ─────────────────────────────────────────────────────────────────────────────
// profile_form_screen.dart
// Kullanıcının mevcut durumunu (operatör, fatura, taahhüt, cayma bedeli,
// kullanım alışkanlıkları) girdiği form ekranı.
// Form gönderilince RecommendationsScreen'e yönlendirilir.
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/recommendation.dart';
import '../../providers/service_provider.dart';
import '../../theme/index.dart';
import 'recommendations_screen.dart';

/// [ProfileFormScreen] — Tarife önerisi alınabilmesi için kullanıcının
/// mevcut durumunu anlatan form ekranı.
/// Riverpod [ConsumerStatefulWidget] tabanlıdır.
class ProfileFormScreen extends ConsumerStatefulWidget {
  const ProfileFormScreen({super.key});

  @override
  ConsumerState<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

/// [_ProfileFormScreenState] — ProfileFormScreen'in state sınıfı.
/// Form kontrolcüleri, seçilen operatör/kitle ve kullanım filtresi durumu burada tutulur.
class _ProfileFormScreenState extends ConsumerState<ProfileFormScreen> {
  // Form doğrulaması için global anahtar.
  final _formKey = GlobalKey<FormState>();

  // Form state
  TargetAudience _selectedAudience = TargetAudience.standart;
  final Set<UsagePreference> _selectedUsagePreferences = {};
  // Kullanıcı yeni müşteri mi? (yeni müşteri fiyatları farklı olabilir)
  bool _isNewCustomer = false;
  // Aylık fatura tutarı metin kontrolcüsü.
  final _billController = TextEditingController();
  // Taahhüde kalan ay sayısı metin kontrolcüsü.
  final _monthsController = TextEditingController();
  // Cayma bedeli tutarı metin kontrolcüsü.
  final _cancellationController = TextEditingController();

  // Kullanım alışkanlığı filtresi
  // true iken minimum GB/dakika/SMS alanları görünür ve API'ye aktarılır.
  bool _isUsageFilterActive = false;
  // Minimum internet (GB) kontrolcüsü.
  final _minDataController = TextEditingController();
  // Minimum dakika kontrolcüsü.
  final _minMinutesController = TextEditingController();
  // Minimum SMS kontrolcüsü.
  final _minSmsController = TextEditingController();

  // Operatör listesi (görsel amaçlı, sadece UI)
  // Mevcut operatör listesi — UI gösterimi için (API isteğine dahil edilmez).
  final List<String> _operators = ['Turkcell', 'Vodafone', 'Türk Telekom'];
  // Varsayılan seçili operatör.
  String _selectedOperator = 'Turkcell';

  @override
  void dispose() {
    _billController.dispose();
    _monthsController.dispose();
    _cancellationController.dispose();
    _minDataController.dispose();
    _minMinutesController.dispose();
    _minSmsController.dispose();
    super.dispose();
  }

  /// [_submit] — Form gönderme metodu.
  /// 1. Formu doğrular; geçersizse durur.
  /// 2. Kullanım filtresi aktifse minimum değerleri ayrıştırır.
  /// 3. [RecommendationRequest] modeli oluşturarak API'ye gönderir.
  /// 4. Hata varsa SnackBar gösterir; başarılıysa RecommendationsScreen'e geçer.
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    double? minDataGb;
    int? minMinutes;
    int? minSms;

    if (_isUsageFilterActive) {
      final rawData = _minDataController.text.replaceAll(',', '.');
      if (rawData.isNotEmpty) minDataGb = double.tryParse(rawData);
      final rawMin = _minMinutesController.text;
      if (rawMin.isNotEmpty) minMinutes = int.tryParse(rawMin);
      final rawSms = _minSmsController.text;
      if (rawSms.isNotEmpty) minSms = int.tryParse(rawSms);
    }

    final request = RecommendationRequest(
      targetAudience: _selectedAudience.value,
      isNewCustomer: _isNewCustomer,
      currentMonthlyBill: double.parse(_billController.text.replaceAll(',', '.')),
      monthsRemainingInContract: int.parse(_monthsController.text),
      estimatedCancellationFee:
          double.parse(_cancellationController.text.replaceAll(',', '.')),
      isUsageFilterActive: _isUsageFilterActive,
      minDataGb: minDataGb,
      minMinutes: minMinutes,
      minSms: minSms,
      usagePreferences:
          _selectedUsagePreferences.map((p) => p.value).toList(),
    );

    final service = ref.read(recommendationServiceProvider);
    await service.fetchRecommendations(request);

    if (!mounted) return;

    if (service.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Hata: ${service.errorMessage}'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const RecommendationsScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(recommendationServiceProvider);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 160,
            pinned: true,
            backgroundColor: AppColors.secondary,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              title: const Text(
                'Tarife Öneri Al',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.secondary, AppColors.primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 56),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(AppRadius.circle),
                          ),
                          child: const Text(
                            'Kişiselleştirilmiş analiz',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        const Text(
                          'Mevcut durumunu gir,\nen karlı tarifeyi bul.',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SectionCard(
                      icon: Icons.person_outline,
                      title: 'Profilin',
                      children: [
                        _FieldLabel('Mevcut Operatör'),
                        const SizedBox(height: AppSpacing.xs),
                        _OperatorSelector(
                          operators: _operators,
                          selected: _selectedOperator,
                          onChanged: (v) =>
                              setState(() => _selectedOperator = v),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _FieldLabel('Kim için?'),
                        const SizedBox(height: AppSpacing.xs),
                        _AudienceSelector(
                          selected: _selectedAudience,
                          onChanged: (v) =>
                              setState(() => _selectedAudience = v),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _FieldLabel('Kullanım tercihlerim'),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'İsteğe bağlı — birden fazla seçebilirsin.',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _UsagePreferenceSelector(
                          selected: _selectedUsagePreferences,
                          onChanged: (prefs) => setState(
                            () => _selectedUsagePreferences
                              ..clear()
                              ..addAll(prefs),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _NewCustomerToggle(
                          value: _isNewCustomer,
                          onChanged: (v) =>
                              setState(() => _isNewCustomer = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _SectionCard(
                      icon: Icons.receipt_long_outlined,
                      title: 'Mevcut Fatura Bilgileri',
                      children: [
                        _FieldLabel('Aylık Fatura Tutarı (TL)'),
                        const SizedBox(height: AppSpacing.xs),
                        _CurrencyField(
                          controller: _billController,
                          hint: 'Örn: 350',
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return 'Aylık faturanı gir';
                            }
                            final parsed =
                                double.tryParse(v.replaceAll(',', '.'));
                            if (parsed == null || parsed <= 0) {
                              return 'Geçerli bir tutar gir';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _SectionCard(
                      icon: Icons.event_outlined,
                      title: 'Taahhüt Durumu',
                      children: [
                        _FieldLabel('Taahhüt Bitimine Kalan Ay'),
                        const SizedBox(height: AppSpacing.xs),
                        _NumberField(
                          controller: _monthsController,
                          hint: 'Örn: 8',
                          suffix: 'ay',
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return 'Kalan ay sayısını gir';
                            }
                            final parsed = int.tryParse(v);
                            if (parsed == null || parsed < 0) {
                              return 'Geçerli bir değer gir (0 veya üzeri)';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _FieldLabel('Tahmini Cayma Bedeli (TL)'),
                        const SizedBox(height: AppSpacing.xs),
                        _CurrencyField(
                          controller: _cancellationController,
                          hint: 'Taahhüt yoksa 0 gir',
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return 'Cayma bedelini gir (taahhüt yoksa 0)';
                            }
                            final parsed =
                                double.tryParse(v.replaceAll(',', '.'));
                            if (parsed == null || parsed < 0) {
                              return 'Geçerli bir tutar gir';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          decoration: BoxDecoration(
                            color: AppColors.info.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(
                              color: AppColors.info.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline,
                                size: 16,
                                color: AppColors.info,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  'Cayma bedelini bilmiyorsan operatörünü ara ya da 0 gir.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: AppColors.info),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    // ── Kullanım Alışkanlıkları Kartı ──────────────────────
                    _SectionCard(
                      icon: Icons.data_usage_outlined,
                      title: 'Kullanım Alışkanlıkları',
                      children: [
                        _UsageFilterToggle(
                          value: _isUsageFilterActive,
                          onChanged: (v) =>
                              setState(() => _isUsageFilterActive = v),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeInOut,
                          child: _isUsageFilterActive
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: AppSpacing.md),
                                    Container(
                                      padding: const EdgeInsets.all(
                                          AppSpacing.sm),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.07),
                                        borderRadius: BorderRadius.circular(
                                            AppRadius.md),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.info_outline,
                                            size: 14,
                                            color: AppColors.primary,
                                          ),
                                          const SizedBox(
                                              width: AppSpacing.xs),
                                          Expanded(
                                            child: Text(
                                              'Girilen değerleri karşılamayan tarifeler listeden çıkarılır.',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: AppColors.primary,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    _FieldLabel(
                                        'Minimum İnternet (GB)'),
                                    const SizedBox(height: AppSpacing.xs),
                                    _UsageNumberField(
                                      controller: _minDataController,
                                      hint: 'Örn: 25',
                                      suffix: 'GB',
                                      icon: Icons.wifi,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    _FieldLabel(
                                        'Minimum Konuşma Süresi (DK)'),
                                    const SizedBox(height: AppSpacing.xs),
                                    _UsageNumberField(
                                      controller: _minMinutesController,
                                      hint: 'Örn: 500',
                                      suffix: 'DK',
                                      icon: Icons.phone_outlined,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    _FieldLabel('Minimum SMS'),
                                    const SizedBox(height: AppSpacing.xs),
                                    _UsageNumberField(
                                      controller: _minSmsController,
                                      hint: 'Örn: 100',
                                      suffix: 'SMS',
                                      icon: Icons.sms_outlined,
                                    ),
                                  ],
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: service.isLoading ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.lg),
                          ),
                        ),
                        icon: service.isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.auto_awesome),
                        label: Text(
                          service.isLoading
                              ? 'Analiz ediliyor...'
                              : 'En Uygun Tarifeleri Göster',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Yardımcı Widget'lar ──────────────────────────────────────────────────────

/// [_SectionCard] — Form bölümlerini (Profilin, Fatura, Taahhüt vb.)
/// çerçeveleyen ikon + başlık + içerik kartı.
class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colorScheme.outline.withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, size: 18, color: AppColors.primary),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),
          ...children,
        ],
      ),
    );
  }
}

/// [_FieldLabel] — Form alanı üzerine yazılan kalın etiket metni widget'ı.
class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
    );
  }
}

/// [_OperatorSelector] — Mevcut operatör listesini chip halinde gösteren seçici.
/// Seçilen operatör [_ChoiceChip] tarafından vurgulanır.
class _OperatorSelector extends StatelessWidget {
  final List<String> operators;
  final String selected;
  final ValueChanged<String> onChanged;

  const _OperatorSelector({
    required this.operators,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: operators
          .map(
            (op) => _ChoiceChip(
              label: op,
              selected: selected == op,
              onTap: () => onChanged(op),
            ),
          )
          .toList(),
    );
  }
}

/// [_UsagePreferenceSelector] — Çoklu seçimli kullanım tercihi chip'leri.
class _UsagePreferenceSelector extends StatelessWidget {
  final Set<UsagePreference> selected;
  final ValueChanged<Set<UsagePreference>> onChanged;

  const _UsagePreferenceSelector({
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: UsagePreference.values.map((pref) {
        final isActive = selected.contains(pref);
        return _ChoiceChip(
          label: pref.label,
          selected: isActive,
          onTap: () {
            final next = Set<UsagePreference>.from(selected);
            if (isActive) {
              next.remove(pref);
            } else {
              next.add(pref);
            }
            onChanged(next);
          },
        );
      }).toList(),
    );
  }
}

/// [_AudienceSelector] — [TargetAudience] enum değerlerini chip olarak
/// listeleyen hedef kitle seçici widget'ı.
class _AudienceSelector extends StatelessWidget {
  final TargetAudience selected;
  final ValueChanged<TargetAudience> onChanged;

  const _AudienceSelector({
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: TargetAudience.values
          .map(
            (a) => _ChoiceChip(
              label: a.label,
              selected: selected == a,
              onTap: () => onChanged(a),
            ),
          )
          .toList(),
    );
  }
}

/// [_ChoiceChip] — Seçili olduğunda dolu (birincil renk) görünen,
/// seçili olmadığında çerçeveli görünen özel chip widget'ı.
/// AnimatedContainer ile geçiş yumuşak yapılır.
class _ChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppRadius.circle),
          border: Border.all(
            color: selected ? AppColors.primary : colorScheme.outline.withValues(alpha: 0.5),
            width: selected ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : colorScheme.onSurface,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

/// [_NewCustomerToggle] — "Yeni Müşteri misin?" soru satırı + toggle switch.
/// Değer değişince [onChanged] callback'ı üst widget'a bildirir.
class _NewCustomerToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _NewCustomerToggle({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Yeni Müşteri misin?',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  Text(
                    'Yeni müşteri fiyatları genellikle daha avantajlıdır.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }
}

/// [_CurrencyField] — Türkish lirası (₺) simgesi ile ondaliklı sayısal
/// girdi alanı. Virgül veya nokta ile ondalik ayıracı desteklenir.
class _CurrencyField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String? Function(String?)? validator;

  const _CurrencyField({
    required this.controller,
    required this.hint,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fillColor = Theme.of(context).inputDecorationTheme.fillColor ??
        colorScheme.surfaceContainerHighest;
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
      ],
      style: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            '₺',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: colorScheme.primary,
            ),
          ),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        filled: true,
        fillColor: fillColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error, width: 2),
        ),
      ),
      validator: validator,
    );
  }
}

/// [_NumberField] — Suf sufix etiketiyle ("ay", "GB" vb.) tam sayı girdi alanı.
/// Yalnızca rakam girişine izin verilir.
class _NumberField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String suffix;
  final String? Function(String?)? validator;

  const _NumberField({
    required this.controller,
    required this.hint,
    required this.suffix,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fillColor = Theme.of(context).inputDecorationTheme.fillColor ??
        colorScheme.surfaceContainerHighest;
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hint,
        suffixText: suffix,
        suffixStyle: TextStyle(
          color: colorScheme.onSurface.withValues(alpha: 0.6),
          fontWeight: FontWeight.w600,
        ),
        filled: true,
        fillColor: fillColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error, width: 2),
        ),
      ),
      validator: validator,
    );
  }
}

// ─── Kullanım Alışkanlığı — Toggle ───────────────────────────────────────────

/// [_UsageFilterToggle] — "Minimum ihtiyaçlarıma göre filtrele" switch’i.
/// Açıldığında GB/dakika/SMS minimum alanları animasyonlu biçimde görünür.
class _UsageFilterToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const _UsageFilterToggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Minimum İhtiyaçlarıma Göre Filtrele',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  Text(
                    'Açıksa yalnızca girilen kotaları karşılayan tarifeler gösterilir.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Kullanım Alışkanlığı — Sayısal Giriş Alanı ──────────────────────────────

/// [_UsageNumberField] — GB/dakika/SMS için ikon + sufix etiketli
/// serbest sayısal girdi alanı (validator olmadan, isteğe bağlı giriş).
class _UsageNumberField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String suffix;
  final IconData icon;

  const _UsageNumberField({
    required this.controller,
    required this.hint,
    required this.suffix,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fillColor = Theme.of(context).inputDecorationTheme.fillColor ??
        colorScheme.surfaceContainerHighest;
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hint,
        suffixText: suffix,
        suffixStyle: TextStyle(
          color: colorScheme.onSurface.withValues(alpha: 0.6),
          fontWeight: FontWeight.w600,
        ),
        prefixIcon: Icon(icon, size: 18, color: colorScheme.primary),
        filled: true,
        fillColor: fillColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: colorScheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
      ),
    );
  }
}
