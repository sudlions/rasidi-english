import 'package:flutter_tts/flutter_tts.dart';

/// نطق الكلمات والجمل بصوت إنجليزي (محرك النطق المدمج في أندرويد، يعمل بدون إنترنت)
class Speaker {
  static final FlutterTts _tts = FlutterTts();
  static bool _ready = false;
  static double rate = 0.45;

  static Future<void> _init() async {
    if (_ready) return;
    try {
      await _tts.setLanguage('en-US');
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(false);
    } catch (_) {}
    _ready = true;
  }

  static Future<void> speak(String text, {bool slow = false}) async {
    await _init();
    try {
      await _tts.stop();
      await _tts.setSpeechRate(slow ? rate * 0.6 : rate);
      await _tts.speak(text);
    } catch (_) {}
  }
}
