// ─────────────────────────────────────────────────────────────────────────────
// favorites_screen.dart
// Kullanıcının favoriye eklediği tarifeleri listeler; favoriden çıkarma ve
// tarife detayına gitme imkânı sunar.
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/index.dart';
import '../../providers/index.dart';
import '../../theme/index.dart';
import '../../utils/index.dart';
import '../../widgets/index.dart';
import '../plans/plan_detail_sheet.dart';
import 'profile_sub_page_layout.dart';

class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({super.key});

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  bool _hasLoaded = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadPlans);
  }

  Future<void> _loadPlans() async {
    final planService = ref.read(planServiceProvider);
    if (planService.plans.isEmpty) {
      await planService.fetchAllPlans();
    }
    if (mounted) {
      setState(() => _hasLoaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final favoriteIds = ref.watch(favoritesProvider);
    final planService = ref.watch(planServiceProvider);
    final favoritePlans = favoriteIds
        .map(planService.getPlanById)
        .whereType<Plan>()
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));

    if (!_hasLoaded && planService.plans.isEmpty && planService.isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Favoriler')),
        body: const AppLoader(message: 'Favorilerin yükleniyor...'),
      );
    }

    return ProfileSubPageLayout(
      title: 'Favoriler',
      subtitle: favoritePlans.isEmpty
          ? 'Beğendiğin tarifeleri kalp ikonuna dokunarak kaydedebilirsin.'
          : '${favoritePlans.length} tarife favorilerinde.',
      children: [
        if (favoritePlans.isEmpty)
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.45,
            child: AppEmptyState(
              title: 'Henüz favori plan yok',
              message:
                  'Tarifeler sekmesinden beğendiğin planları favorilere ekleyebilirsin.',
              icon: Icons.favorite_border,
              actionLabel: 'Tarifelere git',
              onAction: () => Navigator.of(context).pop(),
            ),
          )
        else
          ...favoritePlans.map(
            (plan) => _FavoritePlanTile(
              plan: plan,
              onTap: () => _showDetail(plan),
              onRemove: () async {
                await ref.read(favoritesProvider.notifier).remove(plan.id);
                if (!context.mounted) {
                  return;
                }
                AppSnackBar.showInfo(context, '${plan.name} favorilerden çıkarıldı.');
              },
            ),
          ),
      ],
    );
  }

  void _showDetail(Plan plan) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PlanDetailSheet(plan: plan),
    );
  }
}

class _FavoritePlanTile extends StatelessWidget {
  final Plan plan;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _FavoritePlanTile({
    required this.plan,
    required this.onTap,
    required this.onRemove,
  });

  static const _operatorColors = {
    'Turkcell': Color(0xFFFFCC00),
    'Vodafone': Color(0xFFE60000),
    'Turk Telekom': Color(0xFF005DAA),
    'Türk Telekom': Color(0xFF005DAA),
  };

  @override
  Widget build(BuildContext context) {
    final accent = _operatorColors[plan.operatorName] ?? AppColors.primary;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.xs),
                      ),
                      child: Text(
                        plan.operatorName,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      plan.name,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      formatPrice(plan.effectivePrice),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Favorilerden çıkar',
                onPressed: onRemove,
                icon: const Icon(Icons.favorite, color: AppColors.error),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
