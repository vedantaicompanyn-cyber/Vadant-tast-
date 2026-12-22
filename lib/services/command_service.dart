import 'package:url_launcher/url_launcher.dart';

class VoiceCommand {
  final String reply;
  final Future<void> Function() run;
  const VoiceCommand(this.reply, this.run);
}

class _AppDef {
  final String name, url;
  final List<String> keys;
  const _AppDef(this.name, this.keys, this.url);
}

class CommandService {
  static const _openWords = [
    'kholo', 'khol', 'open', 'chalao', 'chala', 'start', 'launch',
    'खोलो', 'खोल', 'चलाओ', 'चालू',
  ];
  static const _sendWords = [
    'bhejo', 'bhej', 'send', 'likho', 'likh',
    'भेजो', 'भेज', 'लिखो', 'लिख',
  ];
  static const _msgWords = [
    'message', 'msg', 'massage', 'sms', 'text',
    'मैसेज', 'संदेश',
  ];

  static const _apps = <_AppDef>[
    _AppDef('WhatsApp',
        ['whatsapp', 'whats app', 'व्हाट्सएप', 'व्हाट्सऐप', 'वॉट्सऐप'],
        'whatsapp://send'),
    _AppDef('Instagram', ['instagram', 'insta', 'इंस्टाग्राम', 'इंस्टा'],
        'instagram://app'),
    _AppDef('YouTube', ['youtube', 'you tube', 'यूट्यूब'],
        'https://www.youtube.com'),
    _AppDef('Maps', ['maps', 'map', 'मैप्स', 'नक्शा'], 'geo:0,0?q='),
    _AppDef('Dialer', ['dialer', 'dial pad', 'डायलर'], 'tel:'),
    _AppDef('SMS', ['sms app', 'messages app', 'मैसेज ऐप'], 'sms:'),
    _AppDef('Gmail', ['gmail', 'जीमेल'], 'mailto:'),
  ];

  static bool isStop(String raw) {
    final t = raw.toLowerCase().trim();
    const stop = {'stop', 'ruko', 'ruk', 'band', 'bas', 'रुको', 'रुक', 'बंद', 'बस'};
    const filler = {
      'jao', 'karo', 'ab', 'please', 'jarvis', 'friday', 'vedant',
      'जाओ', 'करो', 'अब',
    };
    final words = t.split(RegExp(r'[\s,.!?।]+')).where((w) => w.isNotEmpty);
    return words.any(stop.contains) &&
        words.every((w) => stop.contains(w) || filler.contains(w));
  }

  static String _r(bool hindi, String hi, String en) => hindi ? hi : en;

  static Future<void> _launch(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  static VoiceCommand? parse(String raw, {required bool hindi}) {
    final t = raw.toLowerCase().trim();
    if (t.isEmpty) return null;
    return _parseMessage(raw, t, hindi) ?? _parseOpen(t, hindi);
  }

  static VoiceCommand? _parseOpen(String t, bool hindi) {
    if (!_openWords.any(t.contains)) return null;
    for (final a in _apps) {
      if (a.keys.any(t.contains)) {
        return VoiceCommand(
          _r(hindi, '${a.name} खोल रहा हूँ।', 'Opening ${a.name}.'),
          () => _launch(a.url),
        );
      }
    }
    return null;
  }

  static VoiceCommand? _parseMessage(String raw, String t, bool hindi) {
    final hasSend = _sendWords.any(t.contains);
    final isWa = t.contains('whatsapp') ||
        t.contains('व्हाट्सएप') ||
        t.contains('व्हाट्सऐप');
    final hasMsg = _msgWords.any(t.contains) || isWa;
    if (!hasSend || !hasMsg) return null;

    final isSms = t.contains('sms') && !isWa;

    final numRe = RegExp(r'\+?\d[\d\s\-]{8,14}\d');
    String? num;
    final nm = numRe.firstMatch(raw);
    if (nm != null) {
      num = nm.group(0)!.replaceAll(RegExp(r'[^\d]'), '');
      if (num.length == 10) num = '91$num';
    }

    String body = '';
    final marker = RegExp(r'(?:\bki\b|कि|\bthat\b|\bsaying\b)\s+(.+)$',
            caseSensitive: false, dotAll: true)
        .firstMatch(raw.trim());
    if (marker != null) {
      body = marker.group(1) ?? '';
    } else {
      int best = -1;
      String bw = '';
      for (final w in _sendWords) {
        final i = t.indexOf(w);
        if (i >= 0 &&
            (best < 0 || i < best || (i == best && w.length > bw.length))) {
          best = i;
          bw = w;
        }
      }
      if (best >= 0) {
        var end = best + bw.length;
        final letter = RegExp(r'[a-zA-Z\u0900-\u097F]');
        while (end < raw.length && letter.hasMatch(raw[end])) {
          end++;
        }
        if (end <= raw.length) body = raw.substring(end).trim();
      }
    }
    body = body.replaceAll(numRe, '').trim();

    if (body.isEmpty && num == null) {
      final app = isSms ? 'sms:' : 'whatsapp://send';
      final name = isSms ? 'SMS' : 'WhatsApp';
      return VoiceCommand(
        _r(hindi, '$name खोल रहा हूँ।', 'Opening $name.'),
        () => _launch(app),
      );
    }

    final enc = Uri.encodeComponent(body);
    String url;
    String reply;
    if (isSms) {
      url = 'sms:${num != null ? '+$num' : ''}?body=$enc';
      reply = _r(hindi, 'एसएमएस तैयार है, भेज दो।', 'SMS is ready, just hit send.');
    } else if (num != null) {
      url = 'whatsapp://send?phone=$num&text=$enc';
      reply = _r(hindi, 'मैसेज तैयार है, भेज दो।', 'Message is ready, just hit send.');
    } else {
      url = 'whatsapp://send?text=$enc';
      reply = _r(
          hindi,
          'व्हाट्सऐप में मैसेज तैयार है। कॉन्टैक्ट चुनकर भेज दो।',
          'Your WhatsApp message is ready. Pick a contact and send it.');
    }
    return VoiceCommand(reply, () => _launch(url));
  }
}
