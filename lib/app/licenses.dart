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
  final manifest = await AssetManifest.loadFromAssetBundle(assets);
  final bundled = manifest.listAssets();
  for (final (packages, asset) in const [
    (['Senda voices'], 'assets/licenses/voices.txt'),
    (
      ['Vosk Android', 'Vosk Spanish model', 'Java Native Access'],
      'assets/licenses/offline-speech.txt',
    ),
  ]) {
    if (bundled.contains(asset)) {
      yield LicenseEntryWithLineBreaks(
        packages,
        await assets.loadString(asset),
      );
    }
  }
}
