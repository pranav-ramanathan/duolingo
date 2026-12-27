import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

Stream<LicenseEntry> appLicenses(AssetBundle assets) async* {
  for (final (package, asset) in const [
    ('Fluento', 'assets/licenses/fluento.txt'),
    ('Nunito', 'assets/fonts/OFL.txt'),
  ]) {
    final text = await assets.loadString(asset);
    yield LicenseEntryWithLineBreaks([package], text);
  }
  const voices = 'assets/licenses/voices.txt';
  final manifest = await AssetManifest.loadFromAssetBundle(assets);
  if (manifest.listAssets().contains(voices)) {
    final text = await assets.loadString(voices);
    yield LicenseEntryWithLineBreaks(['Senda voices'], text);
  }
}
