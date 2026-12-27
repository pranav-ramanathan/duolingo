import 'package:flutter/services.dart';

/// Spanish speech using bundled recordings, offline voices and on-device recognition.
/// Starting a new operation interrupts any previous playback or listening.
abstract final class Speech {
  static const _channel = MethodChannel('dev.pranavr.senda/speech');
  static final _spanish = RegExp(
    r'^es(?:[-_][a-z0-9]{1,8})*$',
    caseSensitive: false,
  );

  /// Tries the exact text's recording before local speech synthesis. Returns
  /// true only when the whole utterance has finished playing.
  static Future<bool> speak(
    String text, {
    String locale = 'es-ES',
    double rate = 1.0,
  }) async {
    if (text.trim().isEmpty ||
        !_spanish.hasMatch(locale) ||
        !rate.isFinite ||
        rate <= 0) {
      return false;
    }
    final played = await _invoke<bool>('speak', {
      'text': text,
      'locale': locale,
      'rate': rate,
    });
    return played ?? false;
  }

  /// Call from a microphone action. Requests permission if needed. Returns
  /// null for denial, silence, cancellation or unavailable local recognition.
  static Future<String?> listen({String locale = 'es-ES'}) async {
    if (!_spanish.hasMatch(locale)) return null;
    final result = await _invoke<String>('listen', {'locale': locale});
    final transcript = result?.trim();
    return transcript == null || transcript.isEmpty ? null : transcript;
  }

  /// Cancels playback, recognition or a pending microphone request.
  static Future<void> stop() => _invoke<void>('stop');

  static Future<T?> _invoke<T>(
    String method, [
    Map<String, Object>? args,
  ]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
