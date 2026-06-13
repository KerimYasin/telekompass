// ─────────────────────────────────────────────────────────────────────────────
// notifications_screen.dart
// Kampanya, fiyat ve haber bildirim tercihlerini yöneten ekran.
// Tercihler cihazda yerel olarak saklanır.
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/index.dart';
import '../../theme/index.dart';
import 'profile_sub_page_layout.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(notificationPreferencesProvider);
    final notifier = ref.read(notificationPreferencesProvider.notifier);
    final notificationsEnabled = prefs.pushEnabled;

    return ProfileSubPageLayout(
      title: 'Bildirimler',
      subtitle:
          'Hangi konularda bilgilendirilmek istediğini buradan seçebilirsin.',
      children: [
        ProfileSectionCard(
          title: 'Genel',
          description: 'Tüm bildirimleri tek seferde aç veya kapat.',
          children: [
            ProfileSwitchTile(
              icon: Icons.notifications_active_outlined,
              title: 'Bildirimler',
              subtitle: 'Uygulama bildirimlerini etkinleştir',
              value: prefs.pushEnabled,
              onChanged: notifier.setPushEnabled,
            ),
          ],
        ),
        ProfileSectionCard(
          title: 'Kampanya ve fiyat',
          description: 'Tarife ve operatör güncellemeleri hakkında bilgi al.',
          children: [
            ProfileSwitchTile(
              icon: Icons.local_offer_outlined,
              title: 'Kampanya hatırlatmaları',
              subtitle: 'Favori operatörlerinde yeni kampanyalar',
              value: prefs.campaignReminders && notificationsEnabled,
              onChanged: notificationsEnabled ? notifier.setCampaignReminders : null,
            ),
            const Divider(height: 1),
            ProfileSwitchTile(
              icon: Icons.trending_down,
              title: 'Fiyat düşüşü uyarıları',
              subtitle: 'Favori tarifelerde fiyat değişince haber ver',
              value: prefs.priceDropAlerts && notificationsEnabled,
              onChanged: notificationsEnabled ? notifier.setPriceDropAlerts : null,
            ),
          ],
        ),
        ProfileSectionCard(
          title: 'Haberler',
          description: 'Telekom sektörü ve operatör haberleri.',
          children: [
            ProfileSwitchTile(
              icon: Icons.campaign_outlined,
              title: 'Haber bildirimleri',
              subtitle: 'Önemli sektör haberlerini kaçırma',
              value: prefs.newsUpdates && notificationsEnabled,
              onChanged: notificationsEnabled ? notifier.setNewsUpdates : null,
            ),
            const Divider(height: 1),
            ProfileSwitchTile(
              icon: Icons.calendar_view_week_outlined,
              title: 'Haftalık özet',
              subtitle: 'Her hafta en önemli gelişmeleri özetle',
              value: prefs.weeklySummary && notificationsEnabled,
              onChanged: notificationsEnabled ? notifier.setWeeklySummary : null,
            ),
          ],
        ),
        if (!notificationsEnabled)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: AppColors.info.withValues(alpha: 0.9)),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'Bildirimler kapalıyken alt seçenekler devre dışı kalır. '
                      'Tercihlerin kaydedilir; bildirimleri tekrar açtığında geçerli olur.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
