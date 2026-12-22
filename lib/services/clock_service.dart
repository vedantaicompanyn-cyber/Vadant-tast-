import 'dart:io';
import 'package:android_intent_plus/android_intent.dart';

class ClockCmd {
  final String reply;
  final Future<void> Function() run;
  ClockCmd(this.reply, this.run);
}

class ClockService {
  static ClockCmd? parse(String text) {
    if (!Platform.isAndroid) return null;

    final reminder = _reminder(text);
    if (reminder != null) return reminder;

    final t = text.toLowerCase();

    final isTimer = t.contains('timer') || t.contains('टाइमर');
    final isAlarm = t.contains('alarm') ||
        t.contains('अलार्म') ||
        t.contains('alaram');

    if (isTimer) return _timer(t);
    if (isAlarm) return _alarm(t);
    return null;
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  static ClockCmd? _reminder(String input) {
    const hindiDigits = '०१२३४५६७८९';
    final text = input.trim().replaceAllMapped(
          RegExp(r'[०-९]'),
          (m) => hindiDigits.indexOf(m.group(0)!).toString(),
        );

    final command = RegExp(
      r'[\s,]+(?:yaad\s+dil\w*(?:\s+do)?|याद\s+दिल\S*(?:\s+दो)?)\s*[.!।]?$',
      caseSensitive: false,
    ).firstMatch(text);
    if (command == null) return null;

    final body = text.substring(0, command.start).trim();
    final match = RegExp(
      r'(aaj|आज|kal|कल|parson|parso|परसों|परसो)\s+'
      r'(?:(subah|सुबह|dopahar|दोपहर|shaam|sham|शाम|raat|रात)\s+)?'
      r'(\d{1,2})(?::(\d{2}))?'
      r'(?:\s*(am|pm))?(?:\s+(?:baje|बजे))?[\s,]+(.+)$',
      caseSensitive: false,
    ).firstMatch(body);

    ClockCmd help(String reply) => ClockCmd(reply, () async {});

    if (match == null) {
      return help('Aise bolo: Kal subah 5 baje dawai yaad dilana.');
    }

    final day = match.group(1)!.toLowerCase();
    final part = match.group(2)?.toLowerCase();
    var hour = int.parse(match.group(3)!);
    final minute = int.parse(match.group(4) ?? '0');
    final marker = match.group(5)?.toLowerCase();
    final title = match.group(6)!.trim();

    if (hour > 23 ||
        minute > 59 ||
        title.isEmpty ||
        ((marker != null || part != null) && (hour < 1 || hour > 12))) {
      return help('Time clear nahi hai. Jaise: Kal 17:00 dawai yaad dilana.');
    }

    var offset = const ['aaj', 'आज'].contains(day)
        ? 0
        : const ['kal', 'कल'].contains(day)
            ? 1
            : 2;

    if (marker == 'am') {
      hour %= 12;
    } else if (marker == 'pm') {
      hour = hour % 12 + 12;
    } else if (part == 'subah' || part == 'सुबह') {
      hour %= 12;
    } else if (const ['dopahar', 'दोपहर', 'shaam', 'sham', 'शाम']
        .contains(part)) {
      hour = hour % 12 + 12;
    } else if (part == 'raat' || part == 'रात') {
      if (hour == 12) {
        hour = 0;
        offset += 1;
      } else if (hour >= 6) {
        hour += 12;
      } else {
        offset += 1;
      }
    } else if (hour >= 1 && hour <= 12) {
      return help(
          'Subah ya shaam batao. Jaise: Kal shaam 5 baje dawai yaad dilana.');
    }

    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day + offset, hour, minute);
    if (!start.isAfter(now)) {
      return help('Ye time nikal gaya hai. Aage ka time bolo.');
    }

    final within24 = start.difference(now) < const Duration(hours: 24);
    final hh = _two(start.hour);
    final mm = _two(start.minute);

    Future<void> setAlarm() => AndroidIntent(
          action: 'android.intent.action.SET_ALARM',
          arguments: <String, dynamic>{
            'android.intent.extra.alarm.HOUR': start.hour,
            'android.intent.extra.alarm.MINUTES': start.minute,
            'android.intent.extra.alarm.MESSAGE': title,
            'android.intent.extra.alarm.SKIP_UI': true,
          },
        ).launch();

    Future<void> openCalendar() => AndroidIntent(
          action: 'android.intent.action.INSERT',
          data: 'content://com.android.calendar/events',
          arguments: <String, dynamic>{
            'title': title,
            'beginTime': start.millisecondsSinceEpoch,
            'endTime':
                start.add(const Duration(minutes: 15)).millisecondsSinceEpoch,
          },
        ).launch();

    if (within24) {
      return ClockCmd(
        'Theek hai, $hh:$mm baje $title ka alarm laga raha hoon.',
        () async {
          try {
            await setAlarm();
          } catch (_) {
            try {
              await openCalendar();
            } catch (_) {}
          }
        },
      );
    }

    return ClockCmd(
      'Reminder bana raha hoon. Calendar khule to Save dabao.',
      () async {
        try {
          await openCalendar();
        } catch (_) {}
      },
    );
  }

  static ClockCmd? _timer(String t) {
    int total = 0;
    int grab(String pattern) {
      final m = RegExp(pattern).firstMatch(t);
      return m == null ? 0 : int.parse(m.group(1)!);
    }

    total += grab(r'(\d+)\s*(?:hour|hours|hr|ghante|ghanta|घंटे|घंटा)') * 3600;
    total += grab(r'(\d+)\s*(?:minute|minutes|mins|min|minat|मिनट)') * 60;
    total += grab(r'(\d+)\s*(?:second|seconds|sec|सेकंड|सेकण्ड)');

    if (total <= 0) return null;

    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    final label = [
      if (h > 0) '$h ghanta',
      if (m > 0) '$m minute',
      if (s > 0) '$s second',
    ].join(' ');

    return ClockCmd('Theek hai, $label ka timer laga raha hoon.', () async {
      await AndroidIntent(
        action: 'android.intent.action.SET_TIMER',
        arguments: <String, dynamic>{
          'android.intent.extra.alarm.LENGTH': total,
          'android.intent.extra.alarm.MESSAGE': 'VEDANT AI timer',
          'android.intent.extra.alarm.SKIP_UI': true,
        },
      ).launch();
    });
  }

  static ClockCmd? _alarm(String t) {
    // "10 minute baad alarm" = abhi se 10 minute
    final rel = RegExp(
            r'(\d+)\s*(hours?|hr|ghante|ghanta|घंटे|घंटा|minutes?|mins?|minat|मिनट)\s*(?:baad|bad|later|बाद)')
        .firstMatch(t);
    final relIn = RegExp(r'\bin\s+(\d+)\s*(hours?|hr|minutes?|mins?)').firstMatch(t);
    final r = rel ?? relIn;
    if (r != null) {
      final n = int.parse(r.group(1)!);
      final isHour = RegExp(r'^(h|g|घ)').hasMatch(r.group(2)!);
      final gap = isHour ? Duration(hours: n) : Duration(minutes: n);
      if (gap >= const Duration(hours: 24)) {
        return ClockCmd(
            'Alarm sirf 24 ghante ke andar lag sakta hai.', () async {});
      }
      final at = DateTime.now().add(gap);
      return _setAlarm(at.hour, at.minute);
    }

    final m = RegExp(
            r'(\d{1,2})(?:\s*[:.]\s*(\d{2}))?\s*(?:baje|बजे|am|pm|a\.m|p\.m)?')
        .firstMatch(t);
    if (m == null) return null;

    int h = int.parse(m.group(1)!);
    final min = m.group(2) != null ? int.parse(m.group(2)!) : 0;
    if (h > 23 || min > 59) return null;

    final pm = RegExp(r'\bp\.?m\b').hasMatch(t);
    final am = RegExp(r'\ba\.?m\b').hasMatch(t);
    final subah =
        t.contains('subah') || t.contains('सुबह') || t.contains('morning');
    final dopahar =
        t.contains('dopahar') || t.contains('दोपहर') || t.contains('afternoon');
    final shaam =
        t.contains('shaam') || t.contains('शाम') || t.contains('evening');
    final raat = t.contains('raat') || t.contains('रात') || t.contains('night');

    if (h <= 12) {
      if (pm || shaam || dopahar) {
        if (h < 12) h += 12;
      } else if (raat) {
        if (h == 12) {
          h = 0;
        } else if (h >= 6) {
          h += 12;
        }
      } else if ((am || subah) && h == 12) {
        h = 0;
      }
    }

    return _setAlarm(h, min);
  }

  static ClockCmd _setAlarm(int h, int min) {
    final hh = _two(h);
    final mm = _two(min);

    return ClockCmd('Theek hai, $hh:$mm baje ka alarm laga raha hoon.',
        () async {
      await AndroidIntent(
        action: 'android.intent.action.SET_ALARM',
        arguments: <String, dynamic>{
          'android.intent.extra.alarm.HOUR': h,
          'android.intent.extra.alarm.MINUTES': min,
          'android.intent.extra.alarm.MESSAGE': 'VEDANT AI alarm',
          'android.intent.extra.alarm.SKIP_UI': true,
        },
      ).launch();
    });
  }
}
