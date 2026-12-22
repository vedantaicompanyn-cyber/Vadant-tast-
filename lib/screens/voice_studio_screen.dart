import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/assistant_state.dart';
import '../state/chat_state.dart';
import '../state/voice_studio.dart';
import '../theme.dart';
import '../widgets/glass.dart';

class VoiceStudioScreen extends StatelessWidget {
  const VoiceStudioScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final a = context.watch<ChatState>().agent;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Voice Studio')),
      body: AuroraBackground(
        c1: a.c1,
        c2: a.c2,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: VoiceStudio.instance,
            builder: (_, __) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 56, 16, 28),
              // const nahi: warna slider hilane par card update nahi hota
              // ignore: prefer_const_constructors
              children: [
                // ignore: prefer_const_constructors
                _SlotCard(
                  slot: 'jarvis',
                  title: 'JARVIS',
                  sub: 'Gehri, shaant "Yes sir" wali awaaz',
                  color: Color(0xFF6FE7FF),
                  sampleEn: 'Good evening sir. All systems are online.',
                  sampleHi: 'जी सर, सभी सिस्टम चालू हैं।',
                ),
                const SizedBox(height: 16),
                // ignore: prefer_const_constructors
                _SlotCard(
                  slot: 'friday',
                  title: 'FRIDAY',
                  sub: 'Tez, saaf, female AI awaaz',
                  color: Color(0xFFFF9A3D),
                  sampleEn: 'Hello boss, I am Friday. How can I help?',
                  sampleHi: 'नमस्ते बॉस, मैं फ्राइडे हूँ। बताइए क्या करना है?',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SlotCard extends StatelessWidget {
  final String slot, title, sub, sampleEn, sampleHi;
  final Color color;
  const _SlotCard({
    required this.slot,
    required this.title,
    required this.sub,
    required this.color,
    required this.sampleEn,
    required this.sampleHi,
  });

  Future<void> _preview(BuildContext ctx) async {
    final c = VoiceStudio.instance.cfg(slot);
    final av = ctx.read<AssistantState>();
    final chat = ctx.read<ChatState>();
    await av.voice.loadVoices();
    final loc = (av.voice.localeOf(c.voice) ?? chat.locale).toLowerCase();
    final text = loc.startsWith('hi') ? sampleHi : sampleEn;
    await av.voice.speak(text,
        rate: c.rate, pitch: c.pitch, voiceName: c.voice);
  }

  Future<void> _pick(BuildContext ctx) async {
    final av = ctx.read<AssistantState>();
    final all = await av.voice.loadVoices();
    final list = all.where((v) {
      final l = v['locale']!.toLowerCase().replaceAll('_', '-');
      return l.startsWith('hi') || l.startsWith('en');
    }).toList();
    if (!ctx.mounted) return;

    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      builder: (_) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(18),
              child: Text('$title ki awaaz chuno',
                  style: sora(size: 15, weight: FontWeight.w700, color: color)),
            ),
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Is phone me koi Hindi/English awaaz nahi mili. Settings > Text-to-speech me voice data download karo.',
                          textAlign: TextAlign.center,
                          style: inter(
                              size: 13.5, color: AppColors.textSecondary),
                        ),
                      ),
                    )
                  : ListenableBuilder(
                      listenable: VoiceStudio.instance,
                      builder: (_, __) {
                        final cur = VoiceStudio.instance.cfg(slot).voice;
                        return ListView(
                          children: [
                            ListTile(
                              leading: Icon(
                                  cur == null
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_off,
                                  color: color),
                              title: const Text('Default (phone ki awaaz)'),
                              onTap: () {
                                VoiceStudio.instance
                                    .update(slot, clearVoice: true);
                                _preview(ctx);
                              },
                            ),
                            ...list.map((v) {
                              final sel = v['name'] == cur;
                              return ListTile(
                                leading: Icon(
                                    sel
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_off,
                                    color: color),
                                title: Text(v['name']!,
                                    style: const TextStyle(fontSize: 14)),
                                subtitle: Text(v['locale']!,
                                    style: inter(
                                        size: 11.5,
                                        color: AppColors.textSecondary)),
                                trailing: const Icon(Icons.play_arrow_rounded,
                                    color: Colors.white54),
                                onTap: () async {
                                  await VoiceStudio.instance
                                      .update(slot, voice: v['name']);
                                  _preview(ctx);
                                },
                              );
                            }),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vs = VoiceStudio.instance;
    final c = vs.cfg(slot);
    return GlassCard(
      radius: AppRadius.card,
      border: color,
      padding: const EdgeInsets.all(18),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color.withOpacity(0.20), Colors.transparent],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.graphic_eq_rounded, color: color),
              const SizedBox(width: 8),
              Text(title,
                  style: sora(size: 16, weight: FontWeight.w700, color: color)),
            ],
          ),
          const SizedBox(height: 4),
          Text(sub, style: inter(size: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          GlassCard(
            radius: 16,
            border: color,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onTap: () => _pick(context),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    c.voice ?? 'Default (phone ki awaaz)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.expand_more_rounded, size: 20),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('Pitch'),
              const Spacer(),
              Text(c.pitch.toStringAsFixed(2), style: TextStyle(color: color)),
            ],
          ),
          Slider(
            value: c.pitch.clamp(0.5, 1.6).toDouble(),
            min: 0.5,
            max: 1.6,
            activeColor: color,
            onChanged: (v) => vs.update(slot, pitch: v),
          ),
          Row(
            children: [
              const Text('Speed'),
              const Spacer(),
              Text(c.rate.toStringAsFixed(2), style: TextStyle(color: color)),
            ],
          ),
          Slider(
            value: c.rate.clamp(0.3, 0.8).toDouble(),
            min: 0.3,
            max: 0.8,
            activeColor: color,
            onChanged: (v) => vs.update(slot, rate: v),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _preview(context),
              icon: Icon(Icons.volume_up_rounded, color: color, size: 18),
              label: Text('Awaaz sunao', style: TextStyle(color: color)),
            ),
          ),
        ],
      ),
    );
  }
}
