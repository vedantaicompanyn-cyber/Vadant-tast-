import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../services/api_key.dart';
import '../state/assistant_state.dart';
import '../state/chat_state.dart';
import '../theme.dart';
import '../widgets/glass.dart';

class VisionScreen extends StatefulWidget {
  const VisionScreen({super.key});
  @override
  State<VisionScreen> createState() => _VisionScreenState();
}

class _VisionScreenState extends State<VisionScreen> {
  static const List<String> _models = [
    'gemini-3.8-flash',
    'gemini-3.6-flash',
    'gemini-3.5-flash-lite',
    'gemini-3.1-flash-lite',
    'gemini-flash-latest',
  ];
  static const List<List<String>> _quick = [
    ['Ye kya hai?', 'Is image me kya hai? Hinglish me batao.'],
    ['Text padho', 'Is image me jo bhi text likha hai wo padh ke batao.'],
    ['Hindi me translate', 'Is image ke text ko Hindi me translate karo.'],
    ['Kya galat hai?', 'Is image me kya galat ya kharab dikh raha hai? Hinglish me batao.'],
  ];
  static String? _goodModel;

  final _picker = ImagePicker();
  final _q =
      TextEditingController(text: 'Is image me kya hai? Hinglish me batao.');
  File? _img;
  bool _busy = false;
  String _answer = '';

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  String _mime(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.png')) return 'image/png';
    if (p.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  String _friendly(int? code, String raw) {
    if (code == 429) {
      return 'Gemini ki free limit abhi poori ho gayi hai. Thodi der baad dobara try karo.';
    }
    if (code == 401 || code == 403) {
      return 'API key galat ya band hai.';
    }
    if (code == 400) {
      return 'Request galat gayi. Photo ya sawaal badal ke dekho.';
    }
    if (code == null) {
      return 'Internet ya network me dikkat hai. Connection dekho aur dobara try karo.';
    }
    return 'Gemini abhi jawab nahi de paya (error $code).';
  }

  Future<void> _pick(ImageSource src) async {
    try {
      final x = await _picker.pickImage(
          source: src, maxWidth: 1280, imageQuality: 80);
      if (x == null) return;
      setState(() {
        _img = File(x.path);
        _answer = '';
      });
    } catch (e) {
      setState(() => _answer = 'Image nahi mili: $e');
    }
  }

  Future<String> _callModel(String model, String b64, String mime) async {
    final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent');
    final res = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': ApiKey.value,
          },
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': _q.text.trim()},
                  {
                    'inline_data': {
                      'mime_type': mime,
                      'data': b64,
                    }
                  },
                ]
              }
            ]
          }),
        )
        .timeout(const Duration(seconds: 60));
    if (res.statusCode != 200) {
      throw _ModelError(res.statusCode, res.body);
    }
    final j = jsonDecode(res.body);
    final parts = j['candidates']?[0]?['content']?['parts'];
    final buf = StringBuffer();
    if (parts is List) {
      for (final p in parts) {
        if (p is Map && p['thought'] != true && p['text'] != null) {
          buf.write(p['text']);
        }
      }
    }
    final t = buf.toString().trim();
    if (t.isEmpty) throw _ModelError(204, 'Jawab nahi mila');
    return t;
  }

  Future<void> _ask() async {
    if (_img == null || _busy) return;
    if (ApiKey.value.isEmpty) {
      setState(() => _answer = 'Settings me Gemini API key daalo.');
      return;
    }
    setState(() {
      _busy = true;
      _answer = '';
    });
    try {
      final b64 = base64Encode(await _img!.readAsBytes());
      final mime = _mime(_img!.path);
      final order = <String>[
        if (_goodModel != null) _goodModel!,
        ..._models.where((m) => m != _goodModel),
      ];
      int? lastCode;
      String lastRaw = '';
      String? result;
      for (final m in order) {
        try {
          result = await _callModel(m, b64, mime);
          _goodModel = m;
          break;
        } on _ModelError catch (e) {
          lastCode = e.code;
          lastRaw = e.body;
          if (e.code == 400 || e.code == 401 || e.code == 403) break;
        } catch (e) {
          lastCode = null;
          lastRaw = '$e';
        }
      }
      setState(() => _answer = result ?? _friendly(lastCode, lastRaw));
    } catch (e) {
      setState(() => _answer = 'Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _speak() async {
    if (_answer.isEmpty) return;
    final chat = context.read<ChatState>();
    final av = context.read<AssistantState>();
    await av.voice.init();
    await av.voice.speak(_answer, rate: chat.rate, pitch: chat.pitch);
  }

  void _copy() {
    if (_answer.isEmpty) return;
    Clipboard.setData(ClipboardData(text: _answer));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
          content: Text('Copy ho gaya'), duration: Duration(seconds: 1)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = context.watch<ChatState>().agent;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AuroraBackground(
        c1: a.c1,
        c2: a.c2,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            children: [
              Row(
                children: [
                  Pressable(
                    minSize: 44,
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.08),
                        border:
                            Border.all(color: Colors.white.withOpacity(0.18)),
                      ),
                      child: const Icon(Icons.arrow_back_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('Camera Vision',
                      style: sora(size: 20, weight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 16),
              GlassCard(
                radius: AppRadius.card,
                padding: EdgeInsets.zero,
                child: SizedBox(
                  height: 320,
                  width: double.infinity,
                  child: _img == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.image_search_rounded,
                                size: 56, color: a.c1),
                            const SizedBox(height: 10),
                            Text('Photo chuno ya kheencho',
                                style: inter(
                                    size: 14,
                                    color: AppColors.textSecondary)),
                          ],
                        )
                      : ClipRRect(
                          borderRadius:
                              BorderRadius.circular(AppRadius.card),
                          child: Image.file(_img!, fit: BoxFit.cover),
                        ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: GlassPill(
                      onTap: () => _pick(ImageSource.camera),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.photo_camera_outlined, size: 18),
                          const SizedBox(width: 8),
                          Text('Camera',
                              style: inter(
                                  size: 14, weight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GlassPill(
                      onTap: () => _pick(ImageSource.gallery),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.photo_library_outlined, size: 18),
                          const SizedBox(width: 8),
                          Text('Gallery',
                              style: inter(
                                  size: 14, weight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _quick
                    .map((c) => GestureDetector(
                          onTap: () => setState(() => _q.text = c[1]),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: a.c1.withOpacity(0.12),
                              border: Border.all(
                                  color: a.c1.withOpacity(0.4)),
                            ),
                            child: Text(c[0],
                                style: inter(size: 12.5, color: a.c1)),
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 12),
              GlassCard(
                radius: 22,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: TextField(
                  controller: _q,
                  minLines: 1,
                  maxLines: 3,
                  style: inter(size: 14.5),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Is photo ke bare me poochho...',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Pressable(
                minSize: 52,
                onTap: _ask,
                child: Container(
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    gradient: LinearGradient(colors: [a.c1, a.c2]),
                    boxShadow: [
                      BoxShadow(
                          color: a.c1.withOpacity(0.4), blurRadius: 18),
                    ],
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.4, color: AppColors.onAcc),
                        )
                      : Text('Poochho',
                          style: sora(
                              size: 15,
                              weight: FontWeight.w700,
                              color: AppColors.onAcc)),
                ),
              ),
              if (_answer.isNotEmpty) ...[
                const SizedBox(height: 16),
                GlassCard(
                  radius: AppRadius.card,
                  border: a.c1,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('JAWAB',
                              style: label(size: 10, color: a.c1, em: 0.3)),
                          const Spacer(),
                          Pressable(
                            minSize: 44,
                            onTap: _copy,
                            child: const SizedBox(
                              width: 44,
                              height: 44,
                              child: Icon(Icons.copy_rounded, size: 20),
                            ),
                          ),
                          Pressable(
                            minSize: 44,
                            onTap: _speak,
                            child: const SizedBox(
                              width: 44,
                              height: 44,
                              child: Icon(Icons.volume_up_rounded, size: 22),
                            ),
                          ),
                        ],
                      ),
                      Text(_answer, style: inter(size: 15, height: 1.45)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ModelError implements Exception {
  final int code;
  final String body;
  _ModelError(this.code, this.body);
}
