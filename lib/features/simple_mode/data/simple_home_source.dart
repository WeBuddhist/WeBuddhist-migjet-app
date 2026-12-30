import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_pecha/core/brand/brand.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';

/// Reads the Simple Home and its prayers from the brand's own assets, so
/// they open with no internet.
class SimpleHomeSource {
  const SimpleHomeSource({required this.bundle, this.brandId = Brand.id});

  final AssetBundle bundle;
  final String brandId;

  static String assetPath(String file, {String brandId = Brand.id}) =>
      'brand/$brandId/assets/$file';

  Future<SimpleHome> loadHome() async =>
      SimpleHome.fromJson(await _read('simple_home.json'));

  Future<Map<String, SimplePrayer>> loadPrayers() async => {
    for (final MapEntry(:key, :value)
        in (await _read('simple_prayers.json')).entries)
      key: SimplePrayer.fromJson(value as Map<String, dynamic>),
  };

  Future<Map<String, dynamic>> _read(String file) async =>
      jsonDecode(await bundle.loadString(assetPath(file, brandId: brandId)))
          as Map<String, dynamic>;
}
