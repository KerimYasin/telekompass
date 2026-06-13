/// Geriye dönük importlar için: asıl tema tanımı yalnızca `lib/theme/` altında.
///
/// Tek [ThemeData] / [ColorScheme] kaynağı: [AppThemeData] ve [AppColors].
/// `import 'package:telekompass_mobile/theme/theme.dart';` yerine yaygın kullanım:
/// `import 'package:telekompass_mobile/theme/index.dart';`
library;

export '../theme/app_theme.dart';
export '../theme/theme_data.dart';
