import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../services/ai_engine.dart';
import '../../widgets/ios_widgets.dart';
import '../pos/pos_widgets.dart';

/// ألوان أيقونة الذكاء (تدرج متحرك)
const kAiGradient = [Color(0xFF7D7AFF), Color(0xFF0057E7), Color(0xFF00A2FD), Color(0xFF03B843)];

/// فتح المساعد الذكي كنافذة زجاجية منبثقة
Future<void> showAiAssistant(BuildContext context) {
  HapticFeedback.mediumImpact();
  return showGeneralDialog(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'ai',
    barrierColor: Colors.black.withValues(alpha: 0.3),
    transitionDuration: const Duration(milliseconds: 420),
    pageBuilder: (_, _, _) => const _AiSheet(),
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween(begin: 0.6, end: 1.0).animate(curved),
          alignment: Alignment.bottomCenter,
          child: child,
        ),
      );
    },
  );
}

class _Msg {
  final String text;
  final bool me;
  const _Msg(this.text, this.me);
}

/// المساعد الذكي: يجيب من بيانات الكاشير المحفوظة على الجهاز
/// (المبيعات، الفواتير، الأكثر مبيعاً، نواقص المخزون...).
/// المساعد الذكي: محرك استعلام محلي يجيب من قاعدة البيانات مباشرة.
class _AiSheet extends StatefulWidget {
  const _AiSheet();
  @override
  State<_AiSheet> createState() => _AiSheetState();
}

class _AiSheetState extends State<_AiSheet> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [];
  bool _typing = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<String> _suggestions(AppStrings s) => AiEngine.suggestions(s.isArabic);

  Future<void> _send(String text) async {
    final q = text.trim();
    if (q.isEmpty || _typing) return;
    final s = AppStrings.of(context);
    HapticFeedback.selectionClick();
    setState(() {
      _msgs.add(_Msg(q, true));
      _typing = true;
    });
    _input.clear();
    _toBottom();
    final started = DateTime.now();
    String answer;
    try {
      answer = await AiEngine.instance.ask(q, ar: s.isArabic);
    } catch (e) {
      answer = s.tr('تعذّر تنفيذ الاستعلام: $e', 'Query failed: $e');
    }
    final wait = 450 - DateTime.now().difference(started).inMilliseconds;
    if (wait > 0) await Future.delayed(Duration(milliseconds: wait));
    if (!mounted) return;
    setState(() {
      _typing = false;
      _msgs.add(_Msg(answer, false));
    });
    _toBottom();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent + 80,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mq = MediaQuery.of(context);

    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, mq.padding.top + 40, 10, mq.viewInsets.bottom + mq.padding.bottom + 10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Material(
            type: MaterialType.transparency,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                child: Container(
                  height: mq.size.height * 0.68,
                  decoration: BoxDecoration(
                    color: (dark ? const Color(0xFF1C1C1E) : Colors.white).withValues(alpha: dark ? 0.82 : 0.86),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.1 : 0.6), width: 0.8),
                  ),
                  child: Column(
                    children: [
                      // الرأس
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                        child: Row(
                          children: [
                            const AiOrb(size: 40),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.tr('المساعد الذكي', 'AI Assistant'),
                                      style: TextStyle(
                                          fontSize: 18, fontWeight: FontWeight.w700, color: IosColors.label(context))),
                                  Text(s.tr('يحلل بيانات الكاشير على جهازك', 'Analyzes your on-device POS data'),
                                      style: TextStyle(fontSize: 12.5, color: IosColors.secondary(context))),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: Icon(CupertinoIcons.xmark_circle_fill, color: IosColors.tertiary(context), size: 28),
                            ),
                          ],
                        ),
                      ),
                      Container(height: 0.5, color: IosColors.separator(context)),

                      // الرسائل
                      Expanded(
                        child: _msgs.isEmpty
                            ? ListView(
                                padding: const EdgeInsets.all(20),
                                children: [
                                  const SizedBox(height: 10),
                                  const Center(child: AiOrb(size: 76)),
                                  const SizedBox(height: 14),
                                  Text(
                                    s.tr('كيف أساعدك اليوم؟', 'How can I help today?'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        fontSize: 22, fontWeight: FontWeight.w700, color: IosColors.label(context)),
                                  ),
                                  const SizedBox(height: 18),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: [for (final q in _suggestions(s)) _chip(q)],
                                  ),
                                ],
                              )
                            : ListView.builder(
                                controller: _scroll,
                                padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                                itemCount: _msgs.length + (_typing ? 1 : 0),
                                itemBuilder: (_, i) {
                                  if (i >= _msgs.length) return const _TypingBubble();
                                  final m = _msgs[i];
                                  return _Bubble(msg: m);
                                },
                              ),
                      ),

                      if (_msgs.isNotEmpty)
                        SizedBox(
                          height: 44,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            children: [
                              for (final q in _suggestions(s))
                                Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: _chip(q)),
                            ],
                          ),
                        ),

                      // الإدخال
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: CupertinoTextField(
                                controller: _input,
                                placeholder: s.tr('اسأل عن مبيعاتك...', 'Ask about your sales...'),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                style: TextStyle(color: IosColors.label(context)),
                                decoration: BoxDecoration(
                                  color: IosColors.groupedBg(context).withValues(alpha: 0.9),
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                textInputAction: TextInputAction.send,
                                onSubmitted: _send,
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => _send(_input.text),
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(colors: [AppColors.royal, AppColors.sky]),
                                ),
                                child: const Icon(CupertinoIcons.arrow_up, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(String q) => GestureDetector(
        onTap: () => _send(q),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(q,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600, fontSize: 13.5)),
        ),
      );
}

class _Bubble extends StatelessWidget {
  final _Msg msg;
  const _Bubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    final me = msg.me;
    return Align(
      alignment: me ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.85, end: 1),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => Transform.scale(scale: v, child: child),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.72),
          decoration: BoxDecoration(
            gradient: me ? const LinearGradient(colors: [AppColors.royal, AppColors.sky]) : null,
            color: me ? null : IosColors.groupedBg(context),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            msg.text,
            style: TextStyle(color: me ? Colors.white : IosColors.label(context), fontSize: 15, height: 1.45),
          ),
        ),
      ),
    );
  }
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();
  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(color: IosColors.groupedBg(context), borderRadius: BorderRadius.circular(20)),
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (i) {
                final t = ((_c.value * 3) - i).clamp(0.0, 1.0);
                final up = t < 0.5 ? t * 2 : (1 - t) * 2;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  width: 7,
                  height: 7,
                  transform: Matrix4.translationValues(0, -4 * up, 0),
                  decoration: BoxDecoration(color: IosColors.secondary(context), shape: BoxShape.circle),
                );
              }),
            ),
          ),
        ),
      );
}

/// كرة الذكاء الملونة المتحركة (تُستخدم في الزر العائم وفي الشاشة)
class AiOrb extends StatefulWidget {
  final double size;
  const AiOrb({super.key, this.size = 56});
  @override
  State<AiOrb> createState() => _AiOrbState();
}

class _AiOrbState extends State<AiOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(
            colors: const [...kAiGradient, Color(0xFF7D7AFF)],
            transform: GradientRotation(_c.value * 6.2832),
          ),
          boxShadow: [
            BoxShadow(color: const Color(0xFF0057E7).withValues(alpha: 0.4), blurRadius: size * 0.35, offset: Offset(0, size * 0.1)),
          ],
        ),
        child: child,
      ),
      child: Center(
        child: Icon(Icons.auto_awesome_rounded, color: Colors.white, size: size * 0.5),
      ),
    );
  }
}
