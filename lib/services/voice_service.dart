import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart';
import 'api_key.dart';

class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _player = AudioPlayer();

  bool _ready = false;
  bool _fired = false;
  String _last = '';
  List<String> _localeIds = [];
  void Function(String)? _onFinal;

  int _speakId = 0;
  Completer<void>? _playDone;
  DateTime _gemOffUntil = DateTime.fromMillisecondsSinceEpoch(0);

  String locale = 'hi_IN';
  bool useGemini = true;
  String geminiVoice = 'Kore';
  String lastTtsError = '';
  void Function(String)? onStatus;
  void Function(String)? onError;
  List<Map<String, String>> voices = [];

  Future<bool> init() async {
    if (_ready) return true;
    try {
      _ready = await _stt.initialize(
        onStatus: _handleStatus,
        onError: (e) => onError?.call(e.errorMsg),
      );
      if (_ready) {
        try {
          final list = await _stt.locales();
          _localeIds =
              list.map((l) => l.localeId.replaceAll('-', '_')).toList();
        } catch (_) {}
      }
      await _tts.awaitSpeakCompletion(true);
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  String _pick(String want) {
    final w = want.replaceAll('-', '_');
    if (_localeIds.isEmpty || _localeIds.contains(w)) return w;
    for (final c in ['hi_IN', 'en_IN', 'en_US']) {
      if (_localeIds.contains(c)) return c;
    }
    return _localeIds.first;
  }

  void _handleStatus(String s) {
    onStatus?.call(s);
    if ((s == 'done' || s == 'notListening') &&
        !_fired &&
        _last.trim().isNotEmpty &&
        _onFinal != null) {
      _fired = true;
      _onFinal!(_last);
    }
  }

  Future<List<Map<String, String>>> loadVoices() async {
    if (voices.isNotEmpty) return voices;
    try {
      final r = await _tts.getVoices;
      final list = (r as List)
          .map<Map<String, String>>(
              (e) => {'name': '${e['name']}', 'locale': '${e['locale']}'})
          .toList();
      list.sort((a, b) {
        final c = a['locale']!.compareTo(b['locale']!);
        return c != 0 ? c : a['name']!.compareTo(b['name']!);
      });
      voices = list;
    } catch (_) {}
    return voices;
  }

  String? localeOf(String? name) {
    if (name == null) return null;
    for (final v in voices) {
      if (v['name'] == name) return v['locale'];
    }
    return null;
  }

  Future<void> listen({
    required void Function(String) onPartial,
    required void Function(String) onFinal,
    bool continuous = false,
  }) async {
    if (!_ready) {
      final ok = await init();
      if (!ok) {
        onError?.call('stt_not_ready');
        return;
      }
    }
    _fired = false;
    _last = '';
    _onFinal = onFinal;
    try {
      await _stopSpeaking();
      if (_stt.isListening) await _stt.cancel();
      await _stt.listen(
        localeId: _pick(locale),
        listenFor: Duration(seconds: continuous ? 120 : 30),
        pauseFor: Duration(seconds: continuous ? 10 : 3),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
        ),
        onResult: (r) {
          final t = r.recognizedWords;
          _last = t;
          if (r.finalResult) {
            if (_fired) return;
            _fired = true;
            onFinal(t);
          } else {
            onPartial(t);
          }
        },
      );
    } catch (_) {
      onError?.call('listen_failed');
    }
  }

  String _prep(String t) {
    var s = t
        .replaceAll(RegExp(r'[*#`~>]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (s.length > 700) {
      final cut = s.substring(0, 700);
      final i = [
        cut.lastIndexOf('.'),
        cut.lastIndexOf('?'),
        cut.lastIndexOf('!'),
        cut.lastIndexOf('।'),
      ].reduce(math.max);
      s = i > 200 ? cut.substring(0, i + 1) : cut;
    }
    return s;
  }

  Uint8List _wav(Uint8List pcm, {int rate = 24000}) {
    final h = ByteData(44);
    void s(int o, String t) {
      for (var i = 0; i < 4; i++) {
        h.setUint8(o + i, t.codeUnitAt(i));
      }
    }

    s(0, 'RIFF');
    h.setUint32(4, 36 + pcm.length, Endian.little);
    s(8, 'WAVE');
    s(12, 'fmt ');
    h.setUint32(16, 16, Endian.little);
    h.setUint16(20, 1, Endian.little);
    h.setUint16(22, 1, Endian.little);
    h.setUint32(24, rate, Endian.little);
    h.setUint32(28, rate * 2, Endian.little);
    h.setUint16(32, 2, Endian.little);
    h.setUint16(34, 16, Endian.little);
    s(36, 'data');
    h.setUint32(40, pcm.length, Endian.little);
    return Uint8List.fromList([...h.buffer.asUint8List(), ...pcm]);
  }

  Uint8List _asWav(Uint8List raw) {
    final isWav = raw.length > 4 &&
        raw[0] == 0x52 &&
        raw[1] == 0x49 &&
        raw[2] == 0x46 &&
        raw[3] == 0x46;
    return isWav ? raw : _wav(raw);
  }

  String _short(String s) => s.length > 120 ? s.substring(0, 120) : s;

  Future<Uint8List?> _geminiBytes(String text) async {
    final headers = {
      'Content-Type': 'application/json',
      'x-goog-api-key': ApiKey.value,
    };

    for (final m in ['gemini-3.8-flash-tts', 'gemini-3.8-flash-lite-tts']) {
      try {
        final res = await http
            .post(
              Uri.parse(
                  'https://generativelanguage.googleapis.com/v1beta/interactions'),
              headers: headers,
              body: jsonEncode({
                'model': m,
                'input': [
                  {
                    'type': 'user_input',
                    'content': [
                      {'type': 'text', 'text': text}
                    ]
                  }
                ],
                'response_format': {'type': 'audio'},
                'generation_config': {
                  'speech_config': [
                    {'voice': geminiVoice}
                  ]
                },
              }),
            )
            .timeout(const Duration(seconds: 25));
        if (res.statusCode != 200) {
          lastTtsError = '$m: ${res.statusCode} ${_short(res.body)}';
          continue;
        }
        final j = jsonDecode(res.body);
        String? data;
        final steps = j['steps'];
        if (steps is List) {
          for (final s in steps) {
            final c = s is Map ? s['content'] : null;
            if (c is List) {
              for (final x in c) {
                if (x is Map && x['type'] == 'audio' && x['data'] != null) {
                  data = x['data'] as String;
                }
              }
            }
          }
        }
        if (data == null) {
          lastTtsError = '$m: no audio';
          continue;
        }
        return _asWav(base64Decode(data));
      } catch (e) {
        lastTtsError = '$m: $e';
      }
    }

    try {
      const m = 'gemini-3.1-flash-tts-preview';
      final res = await http
          .post(
            Uri.parse(
                'https://generativelanguage.googleapis.com/v1beta/models/$m:generateContent'),
            headers: headers,
            body: jsonEncode({
              'contents': [
                {
                  'role': 'user',
                  'parts': [
                    {'text': text}
                  ]
                }
              ],
              'generationConfig': {
                'responseModalities': ['AUDIO'],
                'speechConfig': {
                  'voiceConfig': {
                    'prebuiltVoiceConfig': {'voiceName': geminiVoice}
                  }
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) {
        lastTtsError = '$m: ${res.statusCode} ${_short(res.body)}';
        return null;
      }
      final j = jsonDecode(res.body);
      final part = j['candidates']?[0]?['content']?['parts']?[0];
      final data = (part?['inlineData'] ?? part?['inline_data'])?['data'];
      if (data == null) {
        lastTtsError = '$m: no audio';
        return null;
      }
      return _asWav(base64Decode(data as String));
    } catch (e) {
      lastTtsError = 'gemini-3.1-flash-tts-preview: $e';
    }
    return null;
  }

  Future<bool> _geminiSpeak(String text, int id) async {
    final bytes = await _geminiBytes(text);
    if (bytes == null) return false;
    if (id != _speakId) return true;
    final done = Completer<void>();
    _playDone = done;
    final sub = _player.onPlayerComplete.listen((_) {
      if (!done.isCompleted) done.complete();
    });
    try {
      await _player.play(BytesSource(bytes, mimeType: 'audio/wav'));
      await done.future.timeout(const Duration(seconds: 180), onTimeout: () {});
    } catch (_) {
      await sub.cancel();
      return false;
    }
    await sub.cancel();
    return true;
  }

  Future<void> speak(
    String text, {
    double rate = 0.5,
    double pitch = 1.0,
    String? voiceName,
  }) async {
    final id = ++_speakId;
    try {
      await _stt.stop();
    } catch (_) {}
    try {
      await _player.stop();
    } catch (_) {}

    final clean = _prep(text);
    if (clean.isEmpty) return;

    final deviceOnly = (voiceName != null && voiceName.isNotEmpty) ||
        !useGemini ||
        ApiKey.value.isEmpty ||
        DateTime.now().isBefore(_gemOffUntil);

    if (!deviceOnly) {
      final ok = await _geminiSpeak(clean, id);
      if (ok) return;
      _gemOffUntil = DateTime.now().add(const Duration(seconds: 45));
    }
    if (id != _speakId) return;
    await _deviceSpeak(text, rate, pitch, voiceName);
  }

  Future<void> _deviceSpeak(
      String text, double rate, double pitch, String? voiceName) async {
    try {
      String lang;
      if (voiceName != null && voiceName.isNotEmpty) {
        if (voices.isEmpty) await loadVoices();
        lang = (localeOf(voiceName) ?? 'en-IN').replaceAll('_', '-');
        await _tts.setLanguage(lang);
        await _tts.setVoice({'name': voiceName, 'locale': lang});
      } else {
        final hasDeva = RegExp(r'[\u0900-\u097F]').hasMatch(text);
        await _tts.setLanguage(hasDeva ? 'hi-IN' : locale.replaceAll('_', '-'));
      }
      await _tts.setSpeechRate(rate);
      await _tts.setPitch(pitch);
      await _tts.speak(text);
    } catch (_) {}
  }

  Future<void> _stopSpeaking() async {
    _speakId++;
    try {
      await _player.stop();
    } catch (_) {}
    final d = _playDone;
    if (d != null && !d.isCompleted) d.complete();
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<void> stopAll() async {
    _fired = true;
    _onFinal = null;
    _last = '';
    await _stopSpeaking();
    try {
      await _stt.cancel();
    } catch (_) {}
  }
}
