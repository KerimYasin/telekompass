import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Web'de `dart:io` yok; varsayılan HTTP istemcisi ile aynı cache kuralları.
CacheManager buildNewsImageCacheManager() {
  return CacheManager(
    Config(
      'telekompassNewsImages',
      stalePeriod: const Duration(days: 7),
      maxNrOfCacheObjects: 1000,
    ),
  );
}
