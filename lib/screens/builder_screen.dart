import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../services/gemini_service.dart';
import '../theme.dart';
import 'tools_screen.dart';

class BuilderScreen extends StatefulWidget {
  final bool isWeb;
  const BuilderScreen({super.key, required this.isWeb});
  @override
  State<BuilderScreen> createState() => _BuilderScreenState();
}

class _BuilderScreenState extends State<BuilderScreen>
    with SingleTickerProviderStateMixin {
  final _ctrl = TextEditingController();
  late final AnimationController _anim = AnimationController(
      vsync: this, duration: const Duration(seconds: 3))
    ..repeat();
  WebViewController? _wc;
  Timer? _timer;
  bool _busy = false;
  String _code = '';
  int _tab = 0;
  int _step = 0;

  static const _steps = [
    'Idea samajh raha hoon...',
    'Structure bana raha hoon...',
    'Code likh raha hoon...',
    'Polish kar raha hoon...',
  ];

  static const _webPrompt =
      'You are an expert web designer. Output ONE complete self-contained HTML file with inline CSS and JavaScript, modern responsive design, no external dependencies. Return ONLY the code, no explanation.';
  static const _appPrompt =
      'You are an expert Flutter developer. Output a single complete main.dart file that uses only flutter/material and dart core libraries, null-safe and runnable. Return ONLY the code, no explanation.';

  Color get _color => widget.isWeb ? AppColors.accent : AppColors.secondary;

  @override
  void initState() {
    super.initState();
    if (widget.isWeb) {
      _wc = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _anim.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  String _clean(String s) {
    final m = RegExp(r'```[a-zA-Z]*\n([\s\S]*?)```').firstMatch(s);
    return (m != null ? m.group(1)! : s).trim();
  }

  Future<void> _generate() async {
    final p = _ctrl.text.trim();
    if (p.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _step = 0;
      _code = '';
    });
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted && _step < _steps.length - 1) setState(() => _step++);
    });
    final gemini = GeminiService();
    final out = await gemini.send(
      history: [
        {'role': 'user', 'text': p}
      ],
      systemPrompt: widget.isWeb ? _webPrompt : _appPrompt,
      timeoutSec: 90,
    );
    _timer?.cancel();
    if (!mounted) return;
    if (gemini.failed) {
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(out)));
      return;
    }
    final code = _clean(out);
    if (widget.isWeb) _wc?.loadHtmlString(code);
    setState(() {
      _busy = false;
      _code = code;
      _tab = widget.isWeb ? 1 : 0;
    });
  }

  Widget _browserBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.glass,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _color.withOpacity(0.4)),
      ),
      child: Row(
        children: [
          for (final c in [Colors.red, Colors.amber, Colors.green])
            Container(
              width: 9,
              height: 9,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(shape: BoxShape.circle, color: c),
            ),
          const SizedBox(width: 6),
          const Expanded(
            child: Text('preview.local/index.html',
                style: TextStyle(fontSize: 12, color: Colors.white54)),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_busy) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _anim,
              builder: (_, __) => CustomPaint(
                size: const Size(120, 120),
                painter: ToolPainter(
                    widget.isWeb ? 'web' : 'app', _anim.value, _color),
              ),
            ),
            const SizedBox(height: 12),
            Text(_steps[_step], style: TextStyle(color: _color)),
          ],
        ),
      );
    }
    if (_code.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            widget.isWeb
                ? 'Batao kaisi website chahiye, jaise: "ek chai ki dukaan ki dark website"'
                : 'Batao kaisa app chahiye, jaise: "ek simple todo app"',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54),
          ),
        ),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              if (widget.isWeb) ...[
                ChoiceChip(
                  label: const Text('Code'),
                  selected: _tab == 0,
                  onSelected: (_) => setState(() => _tab = 0),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Preview'),
                  selected: _tab == 1,
                  onSelected: (_) => setState(() => _tab = 1),
                ),
              ],
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.copy),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _code));
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Code copy ho gaya')));
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: (widget.isWeb && _tab == 1)
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: WebViewWidget(controller: _wc!),
                  )
                : Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0C1322),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _color.withOpacity(0.3)),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        _code,
                        style: const TextStyle(
                            fontFamily: 'monospace', fontSize: 12),
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isWeb ? 'Website Builder' : 'App Builder'),
        backgroundColor: Colors.transparent,
      ),
      body: Stack(
        children: [
          if (!widget.isWeb)
            Positioned.fill(child: CustomPaint(painter: _GridPainter(_color))),
          Column(
            children: [
              if (widget.isWeb) _browserBar(),
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: _ctrl,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: widget.isWeb
                        ? 'Website ka description likho...'
                        : 'App ka description likho...',
                    filled: true,
                    fillColor: AppColors.glass,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: _color.withOpacity(0.5)),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _busy ? null : _generate,
                    icon: const Icon(Icons.auto_awesome),
                    label: Text(_busy ? 'Ban raha hai...' : 'Generate'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _color,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(child: _body()),
            ],
          ),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  final Color color;
  _GridPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color.withOpacity(0.08)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 28) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => false;
}
