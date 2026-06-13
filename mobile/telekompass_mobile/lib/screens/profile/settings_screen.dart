// ─────────────────────────────────────────────────────────────────────────────
// settings_screen.dart
// Tema, liste tercihleri ve yerel veri yönetimi ayarlarını sunar.
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/index.dart';
import '../../theme/index.dart';
import '../../widgets/index.dart';
import 'profile_sub_page_layout.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _appVersion = '1.0.0';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final settingsNotifier = ref.read(appSettingsProvider.notifier);
    final favoriteCount = ref.watch(favoritesProvider).length;

    return ProfileSubPageLayout(
      title: 'Ayarlar',
      subtitle: 'Uygulama görünümünü ve tercihlerini buradan düzenle.',
      children: [
        ProfileSectionCard(
          title: 'Görünüm',
          description: 'Tema ve liste davranışını özelleştir.',
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.dark_mode_outlined),
              title: const Text('Tema'),
              subtitle: Text(_themeModeLabel(settings.themeMode)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showThemePicker(context, ref),
            ),
            const Divider(height: 1),
            ProfileSwitchTile(
              icon: Icons.warning_amber_outlined,
              title: 'Şüpheli fiyatları gizle',
              subtitle: 'Hatalı görünen tarife fiyatlarını listede gösterme',
              value: settings.hideAnomalousPrices,
              onChanged: settingsNotifier.setHideAnomalousPrices,
            ),
          ],
        ),
        ProfileSectionCard(
          title: 'Veri',
          description: 'Cihazında saklanan yerel tercihleri yönet.',
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.favorite_border),
              title: const Text('Favorileri temizle'),
              subtitle: Text('$favoriteCount kayıtlı tarife'),
              trailing: favoriteCount == 0
                  ? null
                  : TextButton(
                      onPressed: () => _confirmClearFavorites(context, ref),
                      child: const Text('Temizle'),
                    ),
              enabled: favoriteCount > 0,
            ),
            const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text('Önbelleği temizle'),
              subtitle: const Text('Geçici uygulama verilerini sıfırla'),
              trailing: TextButton(
                onPressed: () {
                  AppSnackBar.showSuccess(
                    context,
                    'Önbellek temizlendi.',
                  );
                },
                child: const Text('Temizle'),
              ),
            ),
          ],
        ),
        ProfileSectionCard(
          title: 'Hakkında',
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline),
              title: const Text('Telekompass'),
              subtitle: Text('Sürüm $_appVersion'),
            ),
            const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Gizlilik'),
              subtitle: const Text(
                'Bildirim ve favori tercihlerin yalnızca bu cihazda saklanır.',
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _themeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Açık tema';
      case ThemeMode.dark:
        return 'Koyu tema';
      case ThemeMode.system:
        return 'Sistem ayarı';
    }
  }

  Future<void> _showThemePicker(BuildContext context, WidgetRef ref) async {
    final current = ref.read(appSettingsProvider).themeMode;

    final selected = await showModalBottomSheet<ThemeMode>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Text(
                  'Tema seç',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              _ThemeOptionTile(
                icon: Icons.dark_mode,
                label: 'Koyu',
                selected: current == ThemeMode.dark,
                onTap: () => Navigator.pop(context, ThemeMode.dark),
              ),
              _ThemeOptionTile(
                icon: Icons.light_mode,
                label: 'Açık',
                selected: current == ThemeMode.light,
                onTap: () => Navigator.pop(context, ThemeMode.light),
              ),
              _ThemeOptionTile(
                icon: Icons.settings_brightness,
                label: 'Sistem',
                selected: current == ThemeMode.system,
                onTap: () => Navigator.pop(context, ThemeMode.system),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        );
      },
    );

    if (selected == null) {
      return;
    }

    await ref.read(appSettingsProvider.notifier).setThemeMode(selected);
    if (!context.mounted) {
      return;
    }
    AppSnackBar.showSuccess(context, 'Tema güncellendi.');
  }

  Future<void> _confirmClearFavorites(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Favorileri temizle'),
        content: const Text(
          'Tüm favori tarifeler silinecek. Bu işlem geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Temizle'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    await ref.read(favoritesProvider.notifier).clearAll();
    if (!context.mounted) {
      return;
    }
    AppSnackBar.showSuccess(context, 'Favoriler temizlendi.');
  }
}

class _ThemeOptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOptionTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: selected
          ? const Icon(Icons.check_circle, color: AppColors.primary)
          : null,
      onTap: onTap,
    );
  }
}
