import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/voice_profiles.dart';
import '../services/clock_service.dart';
import '../services/command_service.dart';
import '../services/phone_service.dart';
import '../services/social_service.dart';
import '../services/voice_service.dart';
import 'chat_state.dart';
import 'voice_studio.dart';

enum OrbState { idle, listening, thinking, speaking }

class AssistantState extends ChangeNotifier with WidgetsBindingObserver {
  AssistantState(this.chat) {
    WidgetsBinding.instance.addObserver(this);
    chat.addListener(_syncVoice);
    _syncVoice();
    VoiceStudio.instance.cfg('jarvis'); // saved awaaz pehle se load ho jaaye
    _load();
  }

  static const _wakeWords = [
    'jarvis', 'jarvas', 'jarvish', 'friday', 'vedant', 'vedanta', 'vedaant',
    'जार्विस', 'जारविस', 'जर्विस', 'फ्राइडे', 'फ्राईडे', 'फ्रायडे',
    'वेदांत', 'वेदान्त',
  ];

  static const Map<String, String> _agentVoices = {
    'vedant': 'Orus',
    'jarvis': 'Charon',
    'friday': 'Zephyr',
    'vision': 'Sadaltager',
    'ultron': 'Algenib',
  };

  final ChatState chat;
  final VoiceService voice = VoiceService();

  OrbState orb = OrbState.idle;
  String transcript = '';
  bool handsFree = false;
  bool wakeMode = false;
  bool _wakeActive = false;
  bool _cancelled = false;
  bool _bgPaused = false;
  dynamic _pending;

  bool get wakeListening => _wakeActive;

  double get _rate => VoiceProfile.of(chat.agent).applyRate(chat.rate);
  double get _pitch => VoiceProfile.of(chat.agent).applyPitch(chat.pitch);

  /// Voice Studio me chuni awaaz Jarvis aur Friday par lagti hai.
  Future<void> _say(String text) {
    final slot = VoiceStudio.slotForAgent(chat.agent);
    if (slot == null) {
      return voice.speak(text, rate: _rate, pitch: _pitch);
    }
    final c = VoiceStudio.instance.cfg(slot);
    return voice.speak(text,
        rate: c.rate, pitch: c.pitch, voiceName: c.voice);
  }

  void _syncVoice() {
    final n = chat.agent.name.toLowerCase();
    String v = 'Kore';
    for (final e in _agentVoices.entries) {
      if (n.contains(e.key)) {
        v = e.value;
        break;
      }
    }
    voice.geminiVoice = v;
  }

  @override
  void dispose() {
    chat.removeListener(_syncVoice);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      handsFree = p.getBool('handsFree') ?? false;
      wakeMode = p.getBool('wakeMode') ?? false;
      notifyListeners();
      if (wakeMode) _startWake();
    } catch (_) {}
  }

  Future<void> setHandsFree(bool v) async {
    handsFree = v;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('handsFree', v);
    } catch (_) {}
  }

  Future<void> setWakeMode(bool v) async {
    wakeMode = v;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('wakeMode', v);
    } catch (_) {}
    if (v) {
      _startWake();
    } else if (_wakeActive) {
      _wakeActive = false;
      await voice.stopAll();
      notifyListeners();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      _bgPaused = true;
      if (_wakeActive) {
        _wakeActive = false;
        voice.stopAll();
        notifyListeners();
      }
      if (orb != OrbState.idle) stop();
    } else if (s == AppLifecycleState.resumed) {
      _bgPaused = false;
      if (wakeMode && orb == OrbState.idle) _startWake();
    }
  }

  bool _hasWake(String t) {
    final l = t.toLowerCase();
    return _wakeWords.any(l.contains);
  }

  String _strip(String t) {
    var s = t;
    final l = t.toLowerCase();
    for (final w in _wakeWords) {
      final i = l.indexOf(w);
      if (i >= 0) {
        s = t.substring(0, i) + t.substring(i + w.length);
        break;
      }
    }
    return s
        .replaceFirst(
            RegExp(r'^[\s,]*(hey|hi|ok|okay|हे|ओके)?[\s,]*',
                caseSensitive: false),
            '')
        .trim();
  }

  Future<void> _startWake() async {
    if (!wakeMode || _bgPaused || orb != OrbState.idle || _wakeActive) return;
    _wakeActive = true;
    notifyListeners();

    final ok = await voice.init();
    if (!ok) {
      _wakeActive = false;
      wakeMode = false;
      notifyListeners();
      return;
    }
    if (!wakeMode || orb != OrbState.idle) {
      _wakeActive = false;
      notifyListeners();
      return;
    }

    voice.locale = chat.locale;
    voice.onStatus = (s) {
      if (s != 'done' && s != 'notListening') return;
      if (orb == OrbState.idle && _wakeActive) {
        _wakeActive = false;
        notifyListeners();
        Future.delayed(const Duration(milliseconds: 250), _startWake);
      } else if (orb == OrbState.listening) {
        Future.delayed(const Duration(milliseconds: 900), () {
          if (orb == OrbState.listening && !_cancelled) stop();
        });
      }
    };
    voice.onError = (_) {
      if (orb == OrbState.idle && _wakeActive) {
        _wakeActive = false;
        notifyListeners();
        Future.delayed(const Duration(milliseconds: 400), _startWake);
      } else if (orb == OrbState.listening) {
        stop();
      }
    };

    await voice.listen(
      onPartial: _wakePartial,
      onFinal: _wakeFinal,
      continuous: true,
    );
  }

  void _wakePartial(String t) {
    if (orb == OrbState.idle && _hasWake(t)) {
      _wakeActive = false;
      _cancelled = false;
      orb = OrbState.listening;
      final s = _strip(t);
      transcript = s.isEmpty ? 'Ji, boliye...' : s;
      notifyListeners();
    } else if (orb == OrbState.listening && t.isNotEmpty) {
      final s = _strip(t);
      if (s.isNotEmpty) {
        transcript = s;
        notifyListeners();
      }
    }
  }

  Future<void> _wakeFinal(String t) async {
    if (orb == OrbState.idle && !_hasWake(t)) return;
    final rest = _strip(t);
    _wakeActive = false;
    if (orb == OrbState.idle) {
      _cancelled = false;
      orb = OrbState.listening;
      notifyListeners();
    }
    if (rest.isEmpty) {
      await _greet();
    } else {
      await _handleFinal(rest);
    }
  }

  Future<void> _greet() async {
    final p = VoiceProfile.of(chat.agent);
    final g = chat.locale == 'hi_IN' ? p.greetHi : p.greetEn;
    orb = OrbState.speaking;
    transcript = g;
    notifyListeners();
    await _say(g);
    if (_cancelled) return;
    await _listen();
  }

  Future<void> toggleMic() async {
    if (orb != OrbState.idle) {
      await stop();
      return;
    }
    _cancelled = false;
    if (_wakeActive) {
      _wakeActive = false;
      await voice.stopAll();
    }
    await _listen();
  }

  Future<void> _listen() async {
    voice.onStatus = (s) {
      if ((s == 'done' || s == 'notListening') && orb == OrbState.listening) {
        Future.delayed(const Duration(milliseconds: 900), () {
          if (orb == OrbState.listening && !_cancelled) stop();
        });
      }
    };
    voice.onError = (_) {
      if (orb == OrbState.listening) stop();
    };

    final ok = await voice.init();
    if (!ok) {
      orb = OrbState.idle;
      transcript = 'Mic permission ya speech service nahi mili';
      notifyListeners();
      return;
    }

    orb = OrbState.listening;
    transcript =
        handsFree ? 'Sun raha hoon (hands-free)...' : 'Sun raha hoon...';
    notifyListeners();

    voice.locale = chat.locale;
    await voice.listen(
      onPartial: (t) {
        if (t.isNotEmpty) {
          transcript = t;
          notifyListeners();
        }
      },
      onFinal: _handleFinal,
    );
  }

  Future<void> _answerPending(String t) async {
    final cmd = _pending;
    _pending = null;
    final words = t.toLowerCase().split(RegExp(r'[\s,.!?]+'));
    const yes = {
      'haan', 'han', 'ha', 'yes', 'ok', 'okay', 'bhejo', 'kardo', 'theek',
      'हाँ', 'हां', 'हा', 'ठीक', 'भेजो', 'करदो',
    };
    const no = {
      'cancel', 'nahi', 'nahin', 'no', 'mat', 'रद्द', 'नहीं', 'कैंसल', 'मत',
    };
    final isNo = words.any(no.contains);
    final isYes = !isNo && words.any(yes.contains);

    final msg = isYes ? 'Theek hai.' : 'Cancel kar diya.';
    orb = OrbState.speaking;
    transcript = msg;
    notifyListeners();
    await _say(msg);
    if (isYes && !_cancelled) {
      try {
        await cmd.run();
      } catch (_) {}
    }
    await stop();
  }

  Future<void> _handleFinal(String text) async {
    if (_cancelled) return;
    final t = text.trim();
    if (t.isEmpty) {
      await stop();
      return;
    }
    if (_pending != null) {
      await _answerPending(t);
      return;
    }
    if (handsFree && CommandService.isStop(t)) {
      await stop();
      return;
    }

    transcript = t;
    orb = OrbState.thinking;
    notifyListeners();

    final dynamic cmd = ClockService.parse(t) ??
        SocialService.parse(t) ??
        PhoneService.parse(t) ??
        CommandService.parse(t, hindi: chat.locale == 'hi_IN');

    if (cmd != null) {
      final String cmdReply = cmd.reply as String;
      chat.addLocal(t, cmdReply);
      orb = OrbState.speaking;
      transcript = cmdReply;
      notifyListeners();
      await _say(cmdReply);
      if (_cancelled) return;
      if (SocialService.needsConfirm(cmdReply)) {
        _pending = cmd;
        await _listen();
        return;
      }
      try {
        await cmd.run();
      } catch (_) {
        const msg = 'Ye command abhi nahi chal payi.';
        transcript = msg;
        orb = OrbState.speaking;
        notifyListeners();
        await _say(msg);
      }
      await stop();
      return;
    }

    final reply = await chat.sendMessage(t);
    if (_cancelled) return;
    if (reply.isEmpty) {
      await stop();
      return;
    }

    orb = OrbState.speaking;
    transcript = reply;
    notifyListeners();

    await _say(reply);
    if (_cancelled) return;

    if (handsFree) {
      await _listen();
    } else {
      await stop();
    }
  }

  Future<void> stop() async {
    _cancelled = true;
    _pending = null;
    _wakeActive = false;
    await voice.stopAll();
    orb = OrbState.idle;
    transcript = '';
    notifyListeners();
    if (wakeMode && !_bgPaused) {
      Future.delayed(const Duration(milliseconds: 500), _startWake);
    }
  }
}
