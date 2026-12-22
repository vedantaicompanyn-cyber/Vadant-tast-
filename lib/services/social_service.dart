import 'dart:io';
import 'package:android_intent_plus/android_intent.dart';
import 'package:android_intent_plus/flag.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:url_launcher/url_launcher.dart';
import 'accessibility_bridge.dart';
import 'clock_service.dart';

class _App {
  final String name;
  final List<String> keys;
  final String package;
  final String scheme;
  final String web;
  const _App(this.name, this.keys, this.package, this.scheme, this.web);
}

class SocialService {
  static const _apps = [
    _App('YouTube', ['youtube', 'यूट्यूब', 'यूटयूब'], 'com.google.android.youtube',
        'vnd.youtube://', 'https://www.youtube.com'),
    _App('Facebook', ['facebook', 'फेसबुक'], 'com.facebook.katana',
        'fb://feed', 'https://www.facebook.com'),
    _App('Instagram', ['instagram', 'इंस्टाग्राम', 'insta'],
        'com.instagram.android', 'instagram://app', 'https://www.instagram.com'),
    _App(
        'WhatsApp',
        [
          'whatsapp', 'whatsap', 'watsapp', 'whats app', 'whatsup', 'whats up',
          "what's up", 'what is app', 'vatsap', 'watsup',
          'व्हाट्सएप', 'व्हाट्सऐप', 'वॉट्सऐप', 'वाट्सएप', 'वाट्सऐप', 'व्हॉट्सएप',
          'व्हाट्सअप', 'वॉट्सएप', 'वाट्सअप', 'वॉट्सअप', 'व्हाट्स अप',
          'वाट्स अप', 'वट्सएप', 'वट्सऐप', 'व्हाट्सएप्प', 'ह्वाट्सएप',
        ],
        'com.whatsapp',
        'whatsapp://send',
        'https://wa.me/'),
  ];

  static const _openWords = [
    'kholo', 'khol', 'open', 'chalu', 'start', 'खोल', 'खोलो', 'चालू', 'ओपन'
  ];
  static const _playWords = [
    'chalao', 'play', 'bajao', 'baja', 'sunao', 'lagao', 'चलाओ', 'बजाओ',
    'सुनाओ', 'लगाओ', 'प्ले'
  ];
  static const _songWords = [
    'gaana', 'gana', 'song', 'गाना', 'गाने', 'music', 'video'
  ];
  static const _filler = [
    'youtube', 'यूट्यूब', 'par', 'पर', 'mein', 'me', 'में', 'ka', 'ki', 'ke',
    'ko', 'ek', 'gaana', 'gana', 'song', 'गाना', 'गाने', 'music', 'video',
    'chalao', 'play', 'bajao', 'baja', 'sunao', 'चलाओ', 'बजाओ', 'सुनाओ',
    'lagao', 'लगाओ', 'प्ले', 'please', 'jarvis', 'friday', 'vedant',
  ];
  static const _callPhrases = [
    'call karo', 'call kar', 'call lagao', 'call laga', 'कॉल करो', 'कॉल कर',
    'कॉल लगाओ', 'phone lagao', 'phone karo', 'फोन लगाओ', 'फोन करो',
  ];
  static const _callFiller = [
    'call', 'कॉल', 'phone', 'फोन', 'karo', 'kar', 'lagao', 'laga', 'करो',
    'कर', 'लगाओ', 'लगा', 'ko', 'को', 'ek', 'please', 'jarvis', 'friday',
    'vedant', 'par', 'पर', 'mujhe', 'मुझे', 'milao', 'मिलाओ', 'dial', 'se',
    'से', 'baat', 'बात', 'do', 'de', 'dena', 'dijiye', 'kijiye', 'karna',
    'kro', 'krdo', 'दो', 'दे', 'दीजिये', 'कीजिये', 'करना', 'karein', 'करें',
    'ji', 'जी', 'the', 'to', 'तो',
  ];

  static const Map<String, String> _dev = {
    'क': 'k', 'ख': 'k', 'ग': 'g', 'घ': 'g', 'ङ': 'n', 'च': 'c', 'छ': 'c',
    'ज': 'j', 'झ': 'j', 'ञ': 'n', 'ट': 't', 'ठ': 't', 'ड': 'd', 'ढ': 'd',
    'ण': 'n', 'त': 't', 'थ': 't', 'द': 'd', 'ध': 'd', 'न': 'n', 'प': 'p',
    'फ': 'p', 'ब': 'b', 'भ': 'b', 'म': 'm', 'य': 'y', 'र': 'r', 'ल': 'l',
    'व': 'v', 'श': 's', 'ष': 's', 'स': 's', 'ह': 'h',
    'ं': 'n', 'ँ': 'n',
  };

  static bool _has(String t, List<String> w) => w.any(t.contains);

  static bool needsConfirm(String reply) =>
      reply.endsWith('Haan ya cancel bolo.');

  static _App? _appIn(String t) {
    final flat = t.replaceAll(' ', '');
    for (final a in _apps) {
      for (final k in a.keys) {
        if (k == 'insta') {
          if (RegExp(r'(^|\s)insta(\s|$)').hasMatch(t)) return a;
          continue;
        }
        if (t.contains(k) || flat.contains(k.replaceAll(' ', ''))) return a;
      }
    }
    return null;
  }

  static ClockCmd? parse(String text) {
    if (!Platform.isAndroid) return null;
    final t = text.toLowerCase().trim();
    final app = _appIn(t);
    final num = _number(t);

    if (_has(t, ['accessibility', 'एक्सेसिबिलिटी'])) {
      return ClockCmd(
          'Accessibility settings khol raha hoon, VEDANT AI ko ON kar dijiye.',
          () async {
        try {
          await AndroidIntent(
            action: 'android.settings.ACCESSIBILITY_SETTINGS',
            flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
          ).launch();
        } catch (_) {}
      });
    }

    if (app?.name == 'WhatsApp' && num != null) {
      return _whatsappChat(text.trim(), num);
    }
    if (app?.name == 'WhatsApp' && num == null) {
      final c = _whatsappByName(text.trim());
      if (c != null) return c;
    }

    final isMessage = _has(t, ['message', 'msg', 'मैसेज', 'likho', 'लिखो']);

    // "YouTube band karo" par app na khule
    final closing = RegExp(r'(^|\s)(band|bandh|bund|close|stop|बंद|बन्द)(\s|$)')
        .hasMatch(t);
    if (app != null && closing && !isMessage) {
      // gaana/video ho to media pause (PhoneService) sambhalega
      if (_has(t, _songWords)) return null;
      return ClockCmd(
          '${app.name} ko main band nahi kar sakta, aap khud band kar dijiye.',
          () async {});
    }

    if (!isMessage &&
        num != null &&
        _has(t, ['call', 'कॉल', 'फोन', 'phone', 'dial', 'milao', 'मिलाओ'])) {
      return _call(num);
    }
    final callWord = RegExp(r'(^|\s)(call|कॉल)(\s|$)').hasMatch(t);
    if (!isMessage && num == null && (_has(t, _callPhrases) || callWord)) {
      final name = _stripWords(t, _callFiller);
      if (name.isEmpty) {
        return ClockCmd('Dialer khol raha hoon, number daal lijiye.', () async {
          try {
            await AndroidIntent(
                    action: 'android.intent.action.DIAL', data: 'tel:')
                .launch();
          } catch (_) {}
        });
      }
      return _callByName(name);
    }

    if ((app?.name == 'YouTube' || _has(t, _songWords)) &&
        _has(t, _playWords)) {
      final q = _stripWords(t, _filler);
      if (q.isNotEmpty) return _youtubeSearch(q);
    }

    if (app != null) {
      if (_has(t, ['comment', 'कमेंट', 'reply', 'रिप्लाई', 'जवाब'])) {
        return ClockCmd(
            'Comment aur reply ka feature abhi nahi bana hai, ${app.name} khol deta hoon.',
            () => _open(app));
      }
      final words = t.split(RegExp(r'\s+'));
      if (_has(t, _openWords) || words.length <= 3) {
        return ClockCmd('${app.name} khol raha hoon.', () => _open(app));
      }
    }
    return null;
  }

  static String? _number(String t) {
    final m = RegExp(r'\+?\d[\d\s\-]{6,}\d').firstMatch(t);
    if (m == null) return null;
    final n = m.group(0)!.replaceAll(RegExp(r'[\s\-]'), '');
    return n.length >= 7 ? n : null;
  }

  static String _stripWords(String t, List<String> words) {
    var q = t;
    for (final w in words) {
      q = q.replaceAll(RegExp('(^|\\s)${RegExp.escape(w)}(?=\\s|\$)'), ' ');
    }
    return q.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _skeleton(String s) {
    final b = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final d = _dev[ch];
      if (d != null) {
        b.write(d);
      } else if (RegExp(r'[a-z]').hasMatch(ch)) {
        b.write(ch);
      }
    }
    return b
        .toString()
        .replaceAll('w', 'v')
        .replaceAll('f', 'p')
        .replaceAll('z', 'j')
        .replaceAll('q', 'k')
        .replaceAll('x', 'k')
        .replaceAll(RegExp(r'[aeiouyh]'), '');
  }

  static int _dist(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0);
      cur[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        final x = prev[j] + 1;
        final y = cur[j - 1] + 1;
        final z = prev[j - 1] + cost;
        cur[j] = x < y ? (x < z ? x : z) : (y < z ? y : z);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  static String? _findNumber(List<Contact> list, String name) {
    final q = name.toLowerCase().trim();
    if (q.isEmpty) return null;
    final qs = _skeleton(q);
    final qWords = q.split(RegExp(r'\s+'));
    final withPhone = list.where((c) => c.phones.isNotEmpty).toList();

    String dn(Contact c) => (c.displayName ?? '').toLowerCase().trim();
    String norm(String n) {
      final d = n.replaceAll(RegExp(r'[^\d]'), '');
      return d.length > 10 ? d.substring(d.length - 10) : d;
    }

    final tiers = <bool Function(Contact c)>[
      (c) => dn(c) == q,
      (c) {
        final words = dn(c).split(RegExp(r'\s+'));
        return qWords.every(words.contains);
      },
      (c) {
        if (qs.isEmpty) return false;
        final full = dn(c);
        if (_skeleton(full) == qs) return true;
        return full.split(RegExp(r'\s+')).any((w) => _skeleton(w) == qs);
      },
      (c) {
        if (qs.length < 3) return false;
        final full = dn(c);
        if (_dist(_skeleton(full), qs) <= 1) return true;
        return full
            .split(RegExp(r'\s+'))
            .any((w) => _dist(_skeleton(w), qs) <= 1);
      },
    ];

    for (final test in tiers) {
      final m = withPhone.where(test).toList();
      if (m.isEmpty) continue;
      final distinct = m.map((c) => norm(c.phones.first.number)).toSet();
      return distinct.length == 1 ? m.first.phones.first.number : null;
    }
    return null;
  }

  static ClockCmd _youtubeSearch(String q) {
    final url =
        'https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent(q)}';
    return ClockCmd('YouTube par $q dhundh raha hoon.', () async {
      await _view(url, 'com.google.android.youtube');
    });
  }

  static ClockCmd _whatsappChat(String t, String num) {
    var n = num.replaceAll('+', '');
    if (n.length == 10) n = '91$n';

    String msg = '';
    final m = RegExp(r'(message|msg|likho|मैसेज|लिखो)\s+(.+)$',
            caseSensitive: false, dotAll: true)
        .firstMatch(t);
    if (m != null) {
      msg = m.group(2)!.replaceAll(RegExp(r'\d[\d\s\-]{6,}\d'), '').trim();
    }
    final url = msg.isEmpty
        ? 'https://wa.me/$n'
        : 'https://wa.me/$n?text=${Uri.encodeComponent(msg)}';
    return ClockCmd(
        msg.isEmpty
            ? 'WhatsApp par chat khol raha hoon.'
            : 'Is number par ye message likhun: $msg. Haan ya cancel bolo.',
        () async {
      await _view(url, 'com.whatsapp');
      if (msg.isNotEmpty) await AccessibilityBridge.autoSend();
    });
  }

  static ClockCmd? _whatsappByName(String t) {
    final m = RegExp(r'^(.+?)\s+(?:ko|को)\s+(.*)$',
            caseSensitive: false, dotAll: true)
        .firstMatch(t);
    if (m == null) return null;
    var raw = m.group(1)!.toLowerCase();
    for (final k in _apps[3].keys) {
      raw = raw.replaceAll(k, ' ');
    }
    final name = _stripWords(raw, _callFiller);
    final mm = RegExp(r'(?:message|msg|likho|मैसेज|लिखो)\s+(.+)$',
            caseSensitive: false, dotAll: true)
        .firstMatch(m.group(2)!);
    if (name.isEmpty || mm == null) return null;
    final msg = mm
        .group(1)!
        .replaceFirst(
            RegExp(r'^(bhejo|bhej do|भेजो|भेज दो|karo|kar do|करो|कर दो|ki|कि)(\s+|$)',
                caseSensitive: false),
            '')
        .trim();
    if (msg.isEmpty) return null;
    return ClockCmd(
        '$name ko WhatsApp par ye message likhun: $msg. Haan ya cancel bolo.',
        () async {
      String? number;
      try {
        final st =
            await FlutterContacts.permissions.request(PermissionType.read);
        if (st == PermissionStatus.granted) {
          final list = await FlutterContacts.getAll(
            properties: {ContactProperty.name, ContactProperty.phone},
          );
          number = _findNumber(list, name);
        }
      } catch (_) {}
      if (number == null) {
        await _open(_apps[3]);
        return;
      }
      var n = number.replaceAll(RegExp(r'[^\d]'), '');
      if (n.length == 10) n = '91$n';
      await _view(
          'https://wa.me/$n?text=${Uri.encodeComponent(msg)}', 'com.whatsapp');
      await AccessibilityBridge.autoSend();
    });
  }

  static Future<void> _callNow(String num) async {
    var ok = false;
    try {
      final r = await FlutterPhoneDirectCaller.callNumber(num);
      ok = r == true;
    } catch (_) {}
    if (!ok) {
      try {
        await AndroidIntent(
                action: 'android.intent.action.DIAL', data: 'tel:$num')
            .launch();
      } catch (_) {}
    }
  }

  static ClockCmd _call(String num) {
    return ClockCmd('Call laga raha hoon.', () => _callNow(num));
  }

  static ClockCmd _callByName(String name) {
    return ClockCmd('$name ko call laga raha hoon.', () async {
      String? number;
      try {
        final st =
            await FlutterContacts.permissions.request(PermissionType.read);
        if (st == PermissionStatus.granted) {
          final list = await FlutterContacts.getAll(
            properties: {ContactProperty.name, ContactProperty.phone},
          );
          number = _findNumber(list, name);
        }
      } catch (_) {}
      if (number == null) {
        try {
          await AndroidIntent(action: 'android.intent.action.DIAL', data: 'tel:')
              .launch();
        } catch (_) {}
        return;
      }
      await _callNow(number.replaceAll(RegExp(r'[\s\-]'), ''));
    });
  }

  static Future<bool> _launcher(String pkg) async {
    try {
      final i = AndroidIntent(
        action: 'android.intent.action.MAIN',
        category: 'android.intent.category.LAUNCHER',
        package: pkg,
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      );
      if (await i.canResolveActivity() == true) {
        await i.launch();
        return true;
      }
    } catch (_) {}
    return false;
  }

  static Future<void> _open(_App a) async {
    if (a.name == 'WhatsApp') {
      if (await _launcher('com.whatsapp')) return;
      if (await _launcher('com.whatsapp.w4b')) return;
    }
    final schemes = <String>{
      a.scheme,
      '${a.name.toLowerCase()}://',
    };
    for (final s in schemes) {
      try {
        if (await launchUrl(Uri.parse(s),
            mode: LaunchMode.externalApplication)) {
          return;
        }
      } catch (_) {}
    }
    try {
      await launchUrl(Uri.parse(a.web), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  static Future<void> _view(String url, String package) async {
    try {
      if (await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    try {
      await AndroidIntent(
        action: 'action_view',
        data: url,
        package: package,
        flags: <int>[Flag.FLAG_ACTIVITY_NEW_TASK],
      ).launch();
    } catch (_) {}
  }
}
