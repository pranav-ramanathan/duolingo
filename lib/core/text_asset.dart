import 'dart:convert';

import 'package:flutter/services.dart';

/// Decode local catalogues here so loadString doesn't spawn an isolate above 50 KiB.
Future<String> readTextAsset(AssetBundle bundle, String path) async {
  final data = await bundle.load(path);
  return utf8.decode(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
}
