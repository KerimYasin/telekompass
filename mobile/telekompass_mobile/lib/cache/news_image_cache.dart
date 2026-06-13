import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import 'news_image_cache_io.dart' if (dart.library.html) 'news_image_cache_web.dart';

/// Haber kartları için disk önbelleği: en fazla 1000 dosya, 7 günden eski silinir.
final CacheManager newsImageCacheManager = buildNewsImageCacheManager();
