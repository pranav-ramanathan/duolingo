import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:senda/app/licenses.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the app registers all bundled acknowledgements', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final notices = await appLicenses(rootBundle).toList();
    expect(
      notices.expand((entry) => entry.packages),
      unorderedEquals([
        'Fluento',
        'Nunito',
        'Vosk Android',
        'Vosk Spanish model',
        'Java Native Access',
        if (manifest.listAssets().contains('assets/licenses/voices.txt'))
          'Senda voices',
      ]),
    );
    for (final notice in notices) {
      expect(notice.paragraphs, isNotEmpty);
    }
  });

  test('a build without voice assets keeps both required notices', () async {
    final notices = await appLicenses(_EarlyBundle()).toList();
    expect(notices.expand((entry) => entry.packages), ['Fluento', 'Nunito']);
  });
}

class _EarlyBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage(<String, Object>{})!;
    }
    if (key == 'assets/licenses/voices.txt') {
      throw FlutterError('Missing voice notice');
    }
    return rootBundle.load(key);
  }
}
