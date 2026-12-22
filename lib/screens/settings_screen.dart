import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/agents.dart';
import '../services/api_key.dart';
import '../state/assistant_state.dart';
import '../state/chat_state.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/orb.dart';
import '../widgets/premium_sheet.dart';
import 'theme_picker_screen.dart';
import 'voice_studio_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Widget _pad(Widget c) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: c);

  Widget _sec(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 12),
        child: Text(t, style: label(size: 11)),
      );

  Future<void> _test(BuildContext context, ChatState chat) async {
    final av = context.read<AssistantState>();
    await av.voice.init();
    final text = chat.locale == 'hi_IN'
        ? 'नमस्ते, मैं ${chat.agent.name} हूँ।'
        : 'Hello, I am ${chat.agent.name}.';
    await av.voice.speak(text, rate: chat.rate, pitch: chat.pitch);
  }

  Future<void> _editKey(BuildContext context) async {
    final ctrl = TextEditingController(text: ApiKey.value);
    final key = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Gemini API key'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: const InputDecoration(hintText: 'Key yahan paste karo'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(d, ctrl.text),
              child: const Text('Save')),
        ],
      ),
    );
    if (key == null) return;
    await ApiKey.save(key);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Key save ho gayi')));
    }
  }

  Future<void> _deleteHistory(BuildContext context, ChatState chat) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Saari history delete karein?'),
        content: const Text('Ye wapas nahi aayegi.'),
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
    if (ok != true) return;
    chat.sessions.toList().forEach(chat.deleteSession);
    messenger.showSnackBar(
        const SnackBar(content: Text('History saaf ho gayi')));
  }

  Widget _navTile(BuildContext context, IconData icon, String title,
      String sub, Widget page, Color c) {
    return _pad(GlassCard(
      radius: AppRadius.cardSm,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      onTap: () =>
          Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
      child: ListTile(
        leading: Icon(icon, color: c),
        title: Text(title, style: sora(size: 14.5, weight: FontWeight.w600)),
        subtitle:
            Text(sub, style: inter(size: 12, color: AppColors.textSecondary)),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    ));
  }

  Widget _switch(IconData icon, String title, String sub, bool v,
      ValueChanged<bool> onChanged, Color c) {
    return _pad(GlassCard(
      radius: AppRadius.cardSm,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 10),
        secondary: Icon(icon, color: c),
        title: Text(title, style: sora(size: 14.5, weight: FontWeight.w600)),
        subtitle:
            Text(sub, style: inter(size: 12, color: AppColors.textSecondary)),
        value: v,
        activeColor: c,
        onChanged: onChanged,
      ),
    ));
  }

  Widget _slider(String name, double v, double min, double max, Color c,
      ValueChanged<double> on) {
    return Column(
      children: [
        Row(
          children: [
            Text(name, style: inter(size: 13.5, weight: FontWeight.w600)),
            const Spacer(),
            Text(v.toStringAsFixed(2), style: inter(size: 13, color: c)),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: c,
            inactiveTrackColor: Colors.white.withOpacity(0.18),
            thumbColor: Colors.white,
            overlayColor: c.withOpacity(0.18),
            trackHeight: 3.5,
          ),
          child: Slider(
              value: v.clamp(min, max).toDouble(),
              min: min,
              max: max,
              onChanged: on),
        ),
      ],
    );
  }

  Widget _seg(List<String> labels, int sel, AgentSkin sk,
      ValueChanged<int> onChanged) {
    return _pad(GlassCard(
      radius: AppRadius.cardSm,
      padding: const EdgeInsets.all(4),
      child: Row(
        children: List.generate(labels.length, (i) {
          final on = i == sel;
          return Expanded(
            child: Pressable(
              minSize: 44,
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: on
                      ? LinearGradient(colors: [sk.acc, sk.acc2])
                      : null,
                ),
                child: Text(
                  labels[i],
                  style: inter(
                      size: 13.5,
                      weight: FontWeight.w600,
                      color:
                          on ? AppColors.onAcc : AppColors.textSecondary),
                ),
              ),
            ),
          );
        }),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatState>();
    final av = context.watch<AssistantState>();
    final a = chat.agent;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Settings')),
      body: AuroraBackground(
        c1: a.c1,
        c2: a.c2,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(top: 56, bottom: 28),
            children: [
              _sec('AGENT CHUNO'),
              SizedBox(
                height: 236,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: kAgents.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, i) {
                    final ag = kAgents[i];
                    final locked = ag.premium && !chat.premium;
                    final sel = ag.id == a.id;
                    return SizedBox(
                      width: 156,
                      child: GlassCard(
                        radius: AppRadius.card,
                        border: sel ? ag.c1 : null,
                        padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
                        gradient: sel
                            ? LinearGradient(colors: [
                                ag.c1.withOpacity(0.24),
                                Colors.transparent
                              ])
                            : null,
                        onTap: () {
                          if (locked) {
                            showUpgradeSheet(context);
                          } else {
                            chat.setAgent(ag);
                          }
                        },
                        child: Column(
                          children: [
                            Opacity(
                              opacity: locked ? 0.55 : 1,
                              child: Orb(
                                  state: OrbState.idle, agent: ag, size: 124),
                            ),
                            const SizedBox(height: 8),
                            Text(ag.name,
                                style: sora(
                                    size: 15,
                                    weight: FontWeight.w700,
                                    color: sel ? ag.c1 : null)),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (ag.premium)
                                  const ProBadge()
                                else
                                  Text('FREE',
                                      style: label(size: 9, em: 0.2)),
                                if (locked) ...[
                                  const SizedBox(width: 6),
                                  const Icon(Icons.lock_outline_rounded,
                                      size: 14, color: AppColors.gold),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              _sec('API KEY'),
              _pad(GlassCard(
                radius: AppRadius.cardSm,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                onTap: () => _editKey(context),
                child: ListTile(
                  leading: Icon(Icons.key_rounded, color: a.c1),
                  title: Text('Gemini API key',
                      style: sora(size: 14.5, weight: FontWeight.w600)),
                  subtitle: const Text('Chat, awaaz aur camera ke liye zaroori'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
              )),
              _sec('VOICE'),
              _navTile(context, Icons.graphic_eq_rounded, 'Voice Studio',
                  'Jarvis aur Friday ki awaaz chuno', const VoiceStudioScreen(),
                  a.c1),
              const SizedBox(height: 10),
              _switch(Icons.record_voice_over_rounded, 'Hands-free mode',
                  'Jawab ke baad mic khud chalu. "Ruko" bolke band karo.',
                  av.handsFree, av.setHandsFree, a.c1),
              const SizedBox(height: 10),
              _switch(Icons.hearing_rounded, 'Wake word',
                  'App khuli ho to "Jarvis" ya "Friday" bolke jagao',
                  av.wakeMode, av.setWakeMode, a.c1),
              _sec('AWAAZ  ·  ${a.name.toUpperCase()}'),
              _pad(GlassCard(
                radius: AppRadius.card,
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                child: Column(
                  children: [
                    _slider('Speed', chat.rate, 0.3, 0.8, a.c1,
                        (v) => chat.setVoice(v, chat.pitch)),
                    _slider('Pitch', chat.pitch, 0.6, 1.5, a.c1,
                        (v) => chat.setVoice(chat.rate, v)),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _test(context, chat),
                        icon: Icon(Icons.volume_up_rounded,
                            color: a.c1, size: 18),
                        label: Text('Awaaz sunao',
                            style: inter(
                                size: 13,
                                weight: FontWeight.w600,
                                color: a.c1)),
                      ),
                    ),
                  ],
                ),
              )),
              _sec('JAWAB KI LAMBAI'),
              _seg(const ['Chhota', 'Normal', 'Detail'], chat.replyStyle,
                  a.skin, chat.setReplyStyle),
              _sec('SUNNE KI BHASHA'),
              _seg(const ['Hindi / Hinglish', 'English'],
                  chat.locale == 'hi_IN' ? 0 : 1, a.skin,
                  (i) => chat.setLocale(i == 0 ? 'hi_IN' : 'en_IN')),
              _sec('LOOK'),
              _navTile(context, Icons.palette_outlined, 'Theme',
                  'Background ka style chuno', const ThemePickerScreen(), a.c1),
              _sec('PREMIUM'),
              _switch(Icons.workspace_premium_rounded, 'Premium (test mode)',
                  'Sab agents aur tools unlock', chat.premium, (v) {
                chat.setPremium(v);
                if (!v && chat.agent.premium) chat.setAgent(kAgents.first);
              }, AppColors.gold),
              _sec('DATA'),
              _pad(GlassCard(
                radius: AppRadius.cardSm,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                onTap: () => _deleteHistory(context, chat),
                child: ListTile(
                  leading: const Icon(Icons.delete_sweep_outlined,
                      color: Color(0xFFFF6B7A)),
                  title: Text('Saari chat history delete karo',
                      style: sora(size: 14.5, weight: FontWeight.w600)),
                ),
              )),
              const SizedBox(height: 24),
              Center(
                child: Text('VEDANT AI  ·  v1.0.0',
                    style: inter(size: 12, color: AppColors.textSecondary)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
