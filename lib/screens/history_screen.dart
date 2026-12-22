import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/agents.dart';
import '../models/message.dart';
import '../state/chat_state.dart';
import '../theme.dart';
import '../widgets/glass.dart';

String _fmt(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}  ${two(t.hour)}:${two(t.minute)}';
}

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final a = context.watch<ChatState>().agent;
    return SafeArea(
      child: DefaultTabController(
        length: 2,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 2),
              child: Text('HISTORY', style: orbitron(size: 22, color: a.c1)),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text('Teri baatein aur yaadein',
                  style: TextStyle(color: Colors.white54, fontSize: 12.5)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GlassCard(
                radius: 18,
                padding: const EdgeInsets.all(4),
                child: TabBar(
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: a.c1.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: a.c1.withOpacity(0.6)),
                  ),
                  labelColor: a.c1,
                  unselectedLabelColor: Colors.white54,
                  tabs: const [
                    Tab(height: 38, text: 'App History'),
                    Tab(height: 38, text: 'Smart Memory'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Expanded(
              child: TabBarView(
                children: [_HistoryList(), MemoryView()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryList extends StatefulWidget {
  const _HistoryList();

  @override
  State<_HistoryList> createState() => _HistoryListState();
}

class _HistoryListState extends State<_HistoryList> {
  final _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _showChat(BuildContext context, ChatSession s, Agent ag) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0C1322),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (bctx) => SizedBox(
        height: MediaQuery.of(bctx).size.height * 0.75,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.white24, borderRadius: BorderRadius.circular(4)),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(ag.name, style: orbitron(size: 15, color: ag.c1)),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                children: s.messages
                    .map((m) => Align(
                          alignment: m.isUser
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: GestureDetector(
                            onLongPress: () {
                              Clipboard.setData(ClipboardData(text: m.text));
                              ScaffoldMessenger.of(bctx).showSnackBar(
                                const SnackBar(
                                    content: Text('Copy ho gaya'),
                                    duration: Duration(seconds: 1)),
                              );
                            },
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 4),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(bctx).size.width * 0.75),
                              decoration: BoxDecoration(
                                color: m.isUser
                                    ? ag.c2.withOpacity(0.45)
                                    : Colors.white.withOpacity(0.07),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                    color: m.isUser
                                        ? Colors.white12
                                        : ag.c1.withOpacity(0.35)),
                              ),
                              child: Text(m.text),
                            ),
                          ),
                        ))
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirm(BuildContext context, String title, String body) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        backgroundColor: const Color(0xFF0C1322),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(dctx, true),
              child: const Text('Haan, hatao',
                  style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
    return r == true;
  }

  bool _matches(ChatSession s) {
    if (_q.isEmpty) return true;
    final q = _q.toLowerCase();
    if (s.title.toLowerCase().contains(q)) return true;
    return s.messages.any((m) => m.text.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatState>();
    final hasCurrent = chat.messages.isNotEmpty;
    final all = <ChatSession>[
      if (hasCurrent)
        ChatSession(
          title: chat.messages
              .firstWhere((m) => m.isUser, orElse: () => chat.messages.first)
              .text,
          agentId: chat.agent.id,
          messages: chat.messages,
          time: chat.messages.last.time,
        ),
      ...chat.sessions,
    ];

    if (all.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history, size: 56, color: Colors.white24),
            SizedBox(height: 10),
            Text('Abhi koi history nahi',
                style: TextStyle(color: Colors.white54)),
          ],
        ),
      );
    }

    final items = all.where(_matches).toList();
    final ac = chat.agent.c1;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
          child: TextField(
            controller: _search,
            onChanged: (v) => setState(() => _q = v.trim()),
            decoration: InputDecoration(
              hintText: 'Chat me dhundho...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _q.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _search.clear();
                        setState(() => _q = '');
                      },
                    ),
              filled: true,
              fillColor: Colors.white.withOpacity(0.06),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text('${items.length} chats',
                  style: const TextStyle(color: Colors.white38, fontSize: 12)),
              const Spacer(),
              if (chat.sessions.isNotEmpty)
                TextButton(
                  onPressed: () async {
                    final ok = await _confirm(context, 'Sab hatao?',
                        'Saari purani chats hat jayengi. LIVE chat bachi rahegi.');
                    if (ok) {
                      for (final s in List<ChatSession>.of(chat.sessions)) {
                        chat.deleteSession(s);
                      }
                    }
                  },
                  child: const Text('Clear all',
                      style: TextStyle(color: Colors.redAccent)),
                ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(
                  child: Text('Kuch nahi mila',
                      style: TextStyle(color: Colors.white54)))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final s = items[i];
                    final isCurrent = hasCurrent && identical(s, all.first);
                    final ag = kAgents.firstWhere((x) => x.id == s.agentId,
                        orElse: () => kAgents.first);

                    final card = GlassCard(
                      radius: 20,
                      border: ag.c1,
                      padding: const EdgeInsets.all(12),
                      onTap: () => _showChat(context, s, ag),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: [
                                ag.c1.withOpacity(0.45),
                                ag.c2.withOpacity(0.45)
                              ]),
                            ),
                            child: Center(
                              child: Text(ag.name[0],
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 17)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 3),
                                Text(
                                    '${ag.name}  •  ${_fmt(s.time)}  •  ${s.messages.length} msgs',
                                    style: const TextStyle(
                                        fontSize: 11.5,
                                        color: Colors.white54)),
                              ],
                            ),
                          ),
                          if (isCurrent)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: ag.c1.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: ag.c1.withOpacity(0.6)),
                              ),
                              child: Text('LIVE',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: ag.c1)),
                            )
                          else
                            const Icon(Icons.chevron_right,
                                color: Colors.white38),
                        ],
                      ),
                    );

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: isCurrent
                          ? card
                          : Dismissible(
                              key: ObjectKey(s),
                              direction: DismissDirection.endToStart,
                              confirmDismiss: (_) => _confirm(
                                  context, 'Ye chat hatao?', s.title),
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.4),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Icon(Icons.delete_outline),
                              ),
                              onDismissed: (_) => chat.deleteSession(s),
                              child: card,
                            ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class MemoryScreen extends StatelessWidget {
  const MemoryScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final a = context.watch<ChatState>().agent;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('SMART MEMORY')),
      body: AuroraBackground(
        c1: a.c1,
        c2: a.c2,
        child: const SafeArea(
          child: Padding(
            padding: EdgeInsets.only(top: 56),
            child: MemoryView(),
          ),
        ),
      ),
    );
  }
}

class MemoryView extends StatelessWidget {
  const MemoryView({super.key});

  void _add(BuildContext context, ChatState chat) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (dctx) => AlertDialog(
        backgroundColor: const Color(0xFF0C1322),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('Nayi yaad'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Jaise meri car red hai'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              chat.addMemory(ctrl.text);
              Navigator.pop(dctx);
            },
            child: Text('Save', style: TextStyle(color: chat.agent.c1)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatState>();
    final a = chat.agent;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: GlassCard(
            radius: 18,
            border: a.c1,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(Icons.psychology_outlined, color: a.c1),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Bolo: "yaad rakh meri car red hai" ya neeche Yaad jodo dabao.',
                    style: TextStyle(color: Colors.white60, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              GlassCard(
                radius: 16,
                border: a.c1,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                onTap: () => _add(context, chat),
                child: Row(
                  children: [
                    Icon(Icons.add, size: 18, color: a.c1),
                    const SizedBox(width: 6),
                    Text('Yaad jodo', style: TextStyle(color: a.c1)),
                  ],
                ),
              ),
              const Spacer(),
              Text('${chat.memories.length} yaadein',
                  style: const TextStyle(color: Colors.white38, fontSize: 12)),
              if (chat.memories.isNotEmpty)
                TextButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (d) => AlertDialog(
                        title: const Text('Saari yaadein hatao?'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(d, false),
                              child: const Text('Cancel')),
                          TextButton(
                              onPressed: () => Navigator.pop(d, true),
                              child: const Text('Haan, hatao')),
                        ],
                      ),
                    );
                    if (ok == true) chat.clearMemory();
                  },
                  child: const Text('Clear all',
                      style: TextStyle(color: Colors.redAccent)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: chat.memories.isEmpty
              ? const Center(
                  child: Text('Abhi kuch yaad nahi',
                      style: TextStyle(color: Colors.white54)))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  children: chat.memories
                      .map((m) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: GlassCard(
                              radius: 18,
                              padding:
                                  const EdgeInsets.fromLTRB(14, 6, 6, 6),
                              child: Row(
                                children: [
                                  Icon(Icons.bolt, color: a.c1, size: 18),
                                  const SizedBox(width: 10),
                                  Expanded(child: Text(m)),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 20),
                                    onPressed: () => chat.removeMemory(m),
                                  ),
                                ],
                              ),
                            ),
                          ))
                      .toList(),
                ),
        ),
      ],
    );
  }
}
