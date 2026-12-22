import 'dart:io';
import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter_media_controller/flutter_media_controller.dart';
import 'package:torch_light/torch_light.dart';
import 'package:volume_controller/volume_controller.dart';
import 'clock_service.dart';

class PhoneService {
  static bool _has(String t, List<String> words) =>
      words.any((w) => t.contains(w));

  static bool _isQuestion(String t) {
    const q = {
      'kya', 'kyu', 'kyun', 'kaise', 'kaun', 'kahan', 'what', 'why', 'how',
      'who', 'where', 'क्या', 'क्यों', 'कैसे', 'कौन', 'कहाँ', 'कहां',
    };
    const act = [
      'karo', 'kar do', 'kardo', 'kholo', 'khol do', 'करो', 'कर दो', 'खोलो',
    ];
    final words = t.split(RegExp(r'[\s,.!?।]+'));
    final asks = words.any(q.contains) || t.startsWith('location of ');
    return asks && !_has(t, act);
  }

  static ClockCmd? parse(String text) {
    if (!Platform.isAndroid) return null;
    final t = text.toLowerCase();

    // "Bluetooth kya hai?" jaise sawaal AI ke paas jaayein
    if (_isQuestion(t)) return null;

    if (_has(t, ['torch', 'flashlight', 'flash light', 'टॉर्च', 'फ्लैशलाइट'])) {
      return _torch(t);
    }

    final m = _media(t);
    if (m != null) return m;

    if (_has(t, ['volume', 'वॉल्यूम', 'awaaz', 'आवाज़'])) {
      final v = _volume(t);
      if (v != null) return v;
    }

    if (_has(t, ['bluetooth', 'ब्लूटूथ'])) {
      return _settings('android.settings.BLUETOOTH_SETTINGS', 'Bluetooth');
    }
    if (_has(t, ['wifi', 'wi-fi', 'wi fi', 'वाईफाई', 'वाई-फाई'])) {
      return _settings('android.settings.WIFI_SETTINGS', 'WiFi');
    }
    if (_has(t, ['airplane', 'flight mode', 'एयरप्लेन'])) {
      return _settings('android.settings.AIRPLANE_MODE_SETTINGS', 'Airplane mode');
    }
    if (_has(t, ['location', 'gps', 'लोकेशन'])) {
      return _settings('android.settings.LOCATION_SOURCE_SETTINGS', 'Location');
    }
    if (_has(t, ['brightness', 'ब्राइटनेस'])) {
      return _settings('android.settings.DISPLAY_SETTINGS', 'Display aur brightness');
    }
    if (_has(t, ['battery saver', 'power saving', 'बैटरी सेवर'])) {
      return _settings('android.settings.BATTERY_SAVER_SETTINGS', 'Battery saver');
    }
    if (_has(t, ['do not disturb', 'dnd', 'silent mode', 'sound settings', 'साउंड'])) {
      return _settings('android.settings.SOUND_SETTINGS', 'Sound aur Do Not Disturb');
    }
    if (_has(t, ['storage', 'स्टोरेज'])) {
      return _settings('android.settings.INTERNAL_STORAGE_SETTINGS', 'Storage');
    }
    if (_has(t, ['nfc', 'एनएफसी'])) {
      return _settings('android.settings.NFC_SETTINGS', 'NFC');
    }
    if (_has(t, ['date and time', 'date time', 'तारीख'])) {
      return _settings('android.settings.DATE_SETTINGS', 'Date aur time');
    }
    if (_has(t, ['accessibility', 'एक्सेसिबिलिटी'])) {
      return _settings('android.settings.ACCESSIBILITY_SETTINGS', 'Accessibility');
    }
    if (_has(t, ['app settings', 'all apps', 'installed apps'])) {
      return _settings('android.settings.APPLICATION_SETTINGS', 'Apps');
    }
    if (_has(t, ['camera', 'कैमरा']) &&
        _has(t, ['kholo', 'khol', 'open', 'खोल', 'chalu'])) {
      return ClockCmd('Camera khol raha hoon.', () async {
        try {
          await const AndroidIntent(
                  action: 'android.media.action.STILL_IMAGE_CAMERA')
              .launch();
        } catch (_) {}
      });
    }
    return null;
  }

  static ClockCmd? _media(String t) {
    final n = t.trim().split(RegExp(r'\s+')).length;
    final ctx = _has(t, [
      'gaana', 'gana', 'song', 'track', 'music', 'गाना', 'गाने', 'संगीत'
    ]);

    final pause = (_has(t, ['pause', 'पॉज', 'पाउज']) && n <= 4) ||
        (ctx &&
            n <= 6 &&
            _has(t, ['roko', 'ruko', 'band', 'bandh', 'stop', 'रोक', 'बंद']));
    if (pause) {
      return ClockCmd('Gaana pause kar raha hoon.', () async {
        try {
          await FlutterMediaController.togglePlayPause();
        } catch (_) {}
      });
    }

    final next = n <= 4 &&
        (ctx || t.contains('skip')) &&
        _has(t, ['agla', 'next', 'skip', 'अगला', 'आगे']);
    if (next) {
      return ClockCmd('Agla gaana laga raha hoon.', () async {
        try {
          await FlutterMediaController.nextTrack();
        } catch (_) {}
      });
    }

    final prev = n <= 4 &&
        ctx &&
        _has(t, ['pichla', 'pichhla', 'previous', 'prev', 'पिछला']);
    if (prev) {
      return ClockCmd('Pichla gaana laga raha hoon.', () async {
        try {
          await FlutterMediaController.previousTrack();
        } catch (_) {}
      });
    }

    final play = n <= 3 &&
        ctx &&
        _has(t, ['chalao', 'chala', 'chalu', 'play', 'resume', 'shuru', 'चलाओ', 'चालू']);
    if (play) {
      return ClockCmd('Gaana chala raha hoon.', () async {
        try {
          await FlutterMediaController.togglePlayPause();
        } catch (_) {}
      });
    }
    return null;
  }

  static ClockCmd _torch(String t) {
    final off = _has(t, ['off', 'band', 'bandh', 'बंद', 'बन्द', 'bujha', 'बुझा']);
    if (off) {
      return ClockCmd('Torch band kar raha hoon.', () async {
        try {
          await TorchLight.disableTorch();
        } catch (_) {}
      });
    }
    return ClockCmd('Torch on kar raha hoon.', () async {
      try {
        await TorchLight.enableTorch();
      } catch (_) {}
    });
  }

  static ClockCmd? _volume(String t) {
    final vc = VolumeController.instance;

    if (_has(t, ['unmute', 'अनम्यूट'])) {
      return ClockCmd('Volume wapas chalu kar raha hoon.', () async {
        await vc.setMute(false);
      });
    }
    if (_has(t, ['mute', 'silent', 'म्यूट', 'chup', 'चुप'])) {
      return ClockCmd('Volume mute kar raha hoon.', () async {
        await vc.setMute(true);
      });
    }
    if (_has(t, ['full', 'max', 'poora', 'pura', 'पूरा', 'फुल'])) {
      return ClockCmd('Volume full kar raha hoon.', () async {
        await vc.setVolume(1.0);
      });
    }

    final n = RegExp(r'(\d{1,3})').firstMatch(t);
    if (n != null) {
      final p = int.parse(n.group(1)!).clamp(0, 100);
      return ClockCmd('Volume $p percent kar raha hoon.', () async {
        await vc.setVolume(p / 100);
      });
    }
    if (_has(t, ['badhao', 'badha', 'increase', 'up', 'zyada', 'tez', 'बढ़ा', 'बढ़ाओ'])) {
      return ClockCmd('Volume badha raha hoon.', () async {
        final c = await vc.getVolume();
        await vc.setVolume((c + 0.2).clamp(0.0, 1.0));
      });
    }
    if (_has(t, ['kam', 'ghatao', 'ghata', 'decrease', 'down', 'dheema', 'कम', 'घटा'])) {
      return ClockCmd('Volume kam kar raha hoon.', () async {
        final c = await vc.getVolume();
        await vc.setVolume((c - 0.2).clamp(0.0, 1.0));
      });
    }
    return null;
  }

  static ClockCmd _settings(String action, String name) {
    return ClockCmd('$name ki settings khol raha hoon.', () async {
      try {
        await AndroidIntent(action: action).launch();
      } catch (_) {}
    });
  }
}
