import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/message.dart';
import '../state/assistant_state.dart';
import '../state/chat_state.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/orb.dart';
import '../widgets/premium_sheet.dart';
import 'vision_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  bool _searching = false;
  String _query = '';

  void _down() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent + 120,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _ctrl.text).trim();
    if (text.isEmpty || context.read<ChatState>().loading) return;
    _ctrl.clear();
    final f = context.read<ChatState>().sendMessage(text);
    _down();
    await f;
    _down();
  }

  Future<void> _speak(ChatState chat, String text) async {
    final av = context.read<AssistantState>();
    await av.voice.init();
    await av.voice.speak(text, rate: chat.rate, pitch: chat.pitch);
  }

  void _regen(ChatState chat) {
    final l = chat.messages;
    if (l.length < 2 || l.last.isUser || chat.loading) return;
    if (!l[l.length - 2].isUser) return;
    l.removeLast();
    final u = l.removeLast();
    chat.sendMessage(u.text);
    _down();
  }

  void _showActions(ChatState chat, ChatMessage m) {
    final isLastAi = !m.isUser && identical(m, chat.messages.last);
    showModalBottomSheet(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copy'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: m.text));
                Navigator.pop(sheet);
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Copy ho gaya')));
              },
            ),
            ListTile(
              leading: const Icon(Icons.volume_up_rounded),
              title: const Text('Bol ke sunao'),
              onTap: () {
                Navigator.pop(sheet);
                _speak(chat, m.text);
              },
            ),
            if (isLastAi)
              ListTile(
                leading: const Icon(Icons.refresh_rounded),
                title: const Text('Dobara jawab do'),
                onTap: () {
                  Navigator.pop(sheet);
                  _regen(chat);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Widget _roundBtn(IconData icon, VoidCallback onTap) => Pressable(
        minSize: 44,
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withOpacity(0.08),
            border: Border.all(color: Colors.white.withOpacity(0.18)),
          ),
          child: Icon(icon, size: 20),
        ),
      );

  Widget _suggest(String t, IconData icon, Color c) => Expanded(
        child: GlassCard(
          radius: AppRadius.cardSm,
          padding: const EdgeInsets.all(14),
          onTap: () => _send(t),
          child: Row(
            children: [
              Icon(icon, size: 18, color: c),
              const SizedBox(width: 8),
              Expanded(
                child: Text(t,
                    style: inter(size: 13.5, weight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatState>();
    final av = context.watch<AssistantState>();
    final a = chat.agent;

    final all = chat.messages;
    final msgs = _query.isEmpty
        ? all
        : all
            .where((m) => m.text.toLowerCase().contains(_query.toLowerCase()))
            .toList();
    final typing = chat.loading && _query.isEmpty;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 16, 6),
            child: Row(
              children: [
                Orb(state: av.orb, agent: a, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.name,
                          style: sora(size: 17, weight: FontWeight.w700)),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF45E6A8)),
                          ),
                          const SizedBox(width: 6),
                          Text('Online · Hinglish',
                              style: inter(
                                  size: 11.5,
                                  color: AppColors.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                ),
                _roundBtn(
                    _searching
                        ? Icons.search_off_rounded
                        : Icons.search_rounded, () {
                  setState(() {
                    _searching = !_searching;
                    if (!_searching) _query = '';
                  });
                }),
                const SizedBox(width: 8),
                _roundBtn(Icons.add_comment_outlined, chat.newChat),
              ],
            ),
          ),
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: GlassCard(
                radius: 22,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: TextField(
                  autofocus: true,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Chat me dhundho...',
                    border: InputBorder.none,
                    icon: Icon(Icons.search_rounded, size: 18),
                  ),
                ),
              ),
            ),
          Expanded(
            child: all.isEmpty
                ? ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    children: [
                      Center(
                          child:
                              Orb(state: OrbState.idle, agent: a, size: 170)),
                      Center(
                        child: Text('Kya madad karun?',
                            style: sora(size: 22, weight: FontWeight.w700)),
                      ),
                      const SizedBox(height: 4),
                      Center(
                        child: Text('${a.name} se kuch bhi poochho',
                            style: inter(
                                size: 13, color: AppColors.textSecondary)),
                      ),
                      const SizedBox(height: 20),
                      Row(children: [
                        _suggest('Ek kahani sunao', Icons.menu_book_outlined, a.c1),
                        const SizedBox(width: 10),
                        _suggest('Joke sunao', Icons.sentiment_very_satisfied,
                            a.c2),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [
                        _suggest('Ek shayari sunao', Icons.auto_stories_outlined,
                            a.c1),
                        const SizedBox(width: 10),
                        _suggest('Mujhe motivate karo',
                            Icons.bolt_rounded, a.c2),
                      ]),
                    ],
                  )
                : (msgs.isEmpty
                    ? Center(
                        child: Text('Kuch nahi mila',
                            style: inter(color: AppColors.textSecondary)))
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        itemCount: msgs.length + (typing ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (i == msgs.length) {
                            return _TypingDots(color: a.c1);
                          }
                          final m = msgs[i];
                          return _Bubble(
                            text: m.text,
                            isUser: m.isUser,
                            c1: a.c1,
                            c2: a.c2,
                            onLongPress: () => _showActions(chat, m),
                          );
                        },
                      )),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: GlassCard(
              radius: 30,
              border: a.c1,
              padding: const EdgeInsets.fromLTRB(4, 4, 6, 4),
              child: SizedBox(
                height: 52,
                child: Row(
                  children: [
                    Pressable(
                      minSize: 44,
                      onTap: () {
                        if (!chat.premium) {
                          showUpgradeSheet(context);
                        } else {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const VisionScreen()));
                        }
                      },
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(Icons.image_outlined, size: 22),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        minLines: 1,
                        maxLines: 3,
                        onSubmitted: (_) => _send(),
                        style: inter(size: 15),
                        decoration: InputDecoration(
                          hintText: 'Message likho...',
                          hintStyle: inter(
                              size: 15, color: AppColors.textSecondary),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    Pressable(
                      minSize: 44,
                      onTap: () => _send(),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: [a.c1, a.c2]),
                          boxShadow: [
                            BoxShadow(
                                color: a.c1.withOpacity(0.4), blurRadius: 14)
                          ],
                        ),
                        child: const Icon(Icons.arrow_upward_rounded,
                            color: AppColors.onAcc, size: 22),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final String text;
  final bool isUser;
  final Color c1, c2;
  final VoidCallback onLongPress;
  const _Bubble({
    required this.text,
    required this.isUser,
    required this.c1,
    required this.c2,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final maxW = MediaQuery.of(context).size.width * 0.80;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          constraints: BoxConstraints(maxWidth: maxW),
          decoration: BoxDecoration(
            gradient: isUser ? LinearGradient(colors: [c1, c2]) : null,
            color: isUser ? null : Colors.white.withOpacity(0.07),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(22),
              topRight: const Radius.circular(22),
              bottomLeft: Radius.circular(isUser ? 22 : 6),
              bottomRight: Radius.circular(isUser ? 6 : 22),
            ),
            border: isUser
                ? null
                : Border.all(color: Colors.white.withOpacity(0.14)),
            boxShadow: isUser
                ? [BoxShadow(color: c1.withOpacity(0.25), blurRadius: 16)]
                : null,
          ),
          child: Text(
            text,
            style: inter(
              size: 15,
              height: 1.4,
              weight: isUser ? FontWeight.w600 : FontWeight.w400,
              color: isUser ? AppColors.onAcc : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  final Color color;
  const _TypingDots({required this.color});
  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(3, (i) {
              final v = ((_c.value * 3 - i) % 3).clamp(0.0, 1.0);
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withOpacity(0.3 + 0.7 * (1 - v)),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
