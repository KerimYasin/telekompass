import 'dart:io';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/io_client.dart' as http_io;

/// IO platformlarda kısa bağlantı zaman aşımı ile haber görseli indirmesi.
CacheManager buildNewsImageCacheManager() {
  final client = http_io.IOClient(
    HttpClient()..connectionTimeout = const Duration(seconds: 12),
  );
  return CacheManager(
    Config(
      'telekompassNewsImages',
      stalePeriod: const Duration(days: 7),
      maxNrOfCacheObjects: 1000,
      fileService: HttpFileService(httpClient: client),
    ),
  );
}
