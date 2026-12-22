import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/assistant_state.dart';
import '../state/chat_state.dart';
import '../state/nav_state.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/orb.dart';
import '../widgets/premium_sheet.dart';
import 'settings_screen.dart';
import '../models/agents.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _label(OrbState s) {
    switch (s) {
      case OrbState.idle:
        return 'STANDBY';
      case OrbState.listening:
        return 'SUN RAHA HU';
      case OrbState.thinking:
        return 'SOCH RAHA HU';
      case OrbState.speaking:
        return 'BOL RAHA HU';
    }
  }

  void _ask(BuildContext context, String text) {
    context.read<ChatState>().sendMessage(text);
    navTab.value = 1;
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatState>();
    final av = context.watch<AssistantState>();
    final a = chat.agent;
    final active = av.orb != OrbState.idle;

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 16, 0),
            child: Row(
              children: [
                Orb(state: OrbState.idle, agent: a, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('VEDANT AI',
                          style: sora(
                              size: 19,
                              weight: FontWeight.w700,
                              spacing: 19 * 0.12)),
                      Text(
                        '${a.name.toUpperCase()} · ${chat.premium ? 'PREMIUM' : 'FREE'}',
                        style: inter(
                            size: 11,
                            color: AppColors.textSecondary,
                            spacing: 1.2),
                      ),
                    ],
                  ),
                ),
                Pressable(
                  minSize: 44,
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const SettingsScreen())),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.08),
                      border: Border.all(color: Colors.white.withOpacity(0.18)),
                    ),
                    child: const Icon(Icons.tune_rounded, size: 20),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => LinearGradient(
                colors: const [Colors.white, Colors.white, Colors.transparent],
                stops: [0, (r.width - 56) / r.width, 1],
              ).createShader(r),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(left: 20, right: 56),
                itemCount: kAgents.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, n) {
                  final ag = kAgents[n];
                  final locked = ag.premium && !chat.premium;
                  return AgentChip(
                    text: ag.name,
                    active: ag.id == a.id,
                    skin: ag.skin,
                    locked: locked,
                    onTap: () {
                      if (locked) {
                        showUpgradeSheet(context);
                      } else {
                        chat.setAgent(ag);
                      }
                    },
                  );
                },
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (_, c) {
                final s = math.min(320.0, math.min(c.maxHeight, c.maxWidth - 24));
                return Center(
                  child: GestureDetector(
                    onTap: av.toggleMic,
                    child: AnimatedScale(
                      scale: active ? 1.06 : 1.0,
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutBack,
                      child: Orb(state: av.orb, agent: a, size: s),
                    ),
                  ),
                );
              },
            ),
          ),
          Text(_label(av.orb), style: label(size: 11, color: a.c1)),
          const SizedBox(height: 10),
          SizedBox(
            height: 76,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: active && av.transcript.isNotEmpty
                    ? Text(
                        av.transcript,
                        key: ValueKey('t${av.orb}'),
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: sora(size: 18, weight: FontWeight.w500),
                      )
                    : Column(
                        key: const ValueKey('h'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Orb ko tap karo,',
                              style: sora(
                                  size: 25,
                                  weight: FontWeight.w700,
                                  height: 1.15)),
                          GradientText('aur bolo',
                              style: sora(
                                  size: 25,
                                  weight: FontWeight.w700,
                                  height: 1.15),
                              colors: [a.c1, a.c2]),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final t in const ['Ek kahani sunao', 'Joke sunao']) ...[
                GlassPill(
                  onTap: () => _ask(context, t),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.north_east_rounded, size: 14, color: a.c1),
                      const SizedBox(width: 6),
                      Text(t, style: inter(size: 13.5, weight: FontWeight.w500)),
                    ],
                  ),
                ),
                if (t != 'Joke sunao') const SizedBox(width: 10),
              ],
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
