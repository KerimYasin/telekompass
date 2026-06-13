/// Format price with currency
String formatPrice(double price, {String currency = '₺'}) {
  return '$currency${price.toStringAsFixed(2)}';
}

/// Backend/import: SINIRSIZ DK/SMS kota değeri.
const int kUnlimitedQuota = 999999;

/// Kart rozetlerinde sınırsız gösterimi.
const String kUnlimitedSymbol = '∞';

bool isUnlimitedQuota(int value) => value >= kUnlimitedQuota;

/// Format data size (GB, MB)
String formatDataSize(double dataGb) {
  if (dataGb >= 1) {
    return '${dataGb.toStringAsFixed(1)} GB';
  } else if (dataGb > 0) {
    final mb = dataGb * 1024;
    return '${mb.toStringAsFixed(0)} MB';
  }
  return '0';
}

/// İnternet rozeti: sınırsız → ∞, bilgi yok → 0, aksi halde GB/MB.
String formatPlanDataBadge({
  required bool isUnlimitedData,
  required double dataGb,
}) {
  if (isUnlimitedData) return kUnlimitedSymbol;
  if (dataGb <= 0) return '0';
  return formatDataSize(dataGb);
}

/// Dakika rozeti.
String formatPlanMinutesBadge(int minutes) {
  if (isUnlimitedQuota(minutes)) return kUnlimitedSymbol;
  if (minutes <= 0) return '0';
  return '$minutes';
}

/// SMS rozeti.
String formatPlanSmsBadge(int sms) {
  if (isUnlimitedQuota(sms)) return kUnlimitedSymbol;
  if (sms <= 0) return '0';
  return '$sms';
}

/// Detay ekranı — birimli metin.
String formatPlanDataDetail({
  required bool isUnlimitedData,
  required double dataGb,
}) {
  if (isUnlimitedData) return 'Sınırsız İnternet';
  if (dataGb <= 0) return '0';
  return formatDataSize(dataGb);
}

String formatPlanMinutesDetail(int minutes) {
  if (isUnlimitedQuota(minutes)) return 'Sınırsız Dakika';
  if (minutes <= 0) return '0';
  return '$minutes Dakika';
}

String formatPlanSmsDetail(int sms) {
  if (isUnlimitedQuota(sms)) return 'Sınırsız SMS';
  if (sms <= 0) return '0';
  return '$sms SMS';
}

/// Format minutes
String formatMinutes(int minutes) {
  if (minutes >= 60) {
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    if (mins > 0) {
      return '${hours}h ${mins}m';
    }
    return '${hours}h';
  }
  return '${minutes}m';
}

/// Format date
String formatDate(DateTime date) {
  return '${date.day}/${date.month}/${date.year}';
}

/// Format time
String formatTime(DateTime dateTime) {
  return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
}

/// Get initials from name
String getInitials(String name) {
  return name
      .split(' ')
      .map((e) => e.isNotEmpty ? e[0].toUpperCase() : '')
      .join()
      .substring(0, 2);
}

/// Truncate text with ellipsis
String truncateText(String text, int maxLength) {
  if (text.length <= maxLength) return text;
  return '${text.substring(0, maxLength)}...';
}
