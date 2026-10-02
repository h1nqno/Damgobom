import 'dart:async';

import 'package:flutter/material.dart';

import 'design.dart';

// First-run start screen. Its first frame is identical to the launch splash
// (cream background, 96pt logo at center) so it takes over seamlessly, then:
// the logo shrinks and rises, the headline fades in line by line, and the
// start buttons appear. With reduced motion everything is shown at once.
class Onboarding extends StatefulWidget {
  const Onboarding({super.key, required this.onGuest, required this.onDone});

  /// Persists the guest choice; returns false when saving failed.
  final Future<bool> Function() onGuest;

  /// Called after the exit fade so the caller can remove this screen.
  final VoidCallback onDone;

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> with TickerProviderStateMixin {
  static const lines = ['나중에 볼 것들,', '이제 나의 것으로.'];
  static const logoEnd = 72.0; // Launch logo is 96.

  late final logo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  late final text = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final actions = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  late final exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  bool busy = false, ready = false;
  // Inline, so it never covers the buttons the way a SnackBar would.
  String? hint;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (logo.isAnimating || logo.isCompleted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      logo.value = 1;
      text.value = 1;
      actions.value = 1;
      ready = true;
    } else {
      unawaited(play());
    }
  }

  Future<void> play() async {
    await logo.forward();
    if (!mounted) return;
    await text.forward();
    if (!mounted) return;
    await actions.forward();
    if (mounted) setState(() => ready = true);
  }

  // Guest data lives only on this device, so confirm before starting.
  Future<bool> confirmGuest() => confirm(
    context,
    title: '게스트로 시작할까요?',
    message:
        '게스트로 이용하면 보관함이 이 기기에만 저장돼요.\n'
        '앱을 삭제하면 저장한 링크와 메모가 모두 사라지고 복구할 수 없어요.',
    confirmLabel: '게스트로 시작',
  );

  Future<void> guest() async {
    if (busy || !await confirmGuest() || !mounted) return;
    setState(() => busy = true);
    if (!await widget.onGuest()) {
      if (mounted) setState(() => busy = false);
      return;
    }
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      exit.value = 1;
    } else {
      await exit.forward();
    }
    widget.onDone();
  }

  @override
  void dispose() {
    logo.dispose();
    text.dispose();
    actions.dispose();
    exit.dispose();
    super.dispose();
  }

  // Each line fades in while rising slightly; the second starts a beat later.
  Widget fadeLine(int index) {
    final reveal = CurvedAnimation(
      parent: text,
      curve: Interval(index * .35, index * .35 + .65, curve: Curves.easeOut),
    );
    return FadeTransition(
      opacity: reveal,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, .3),
          end: Offset.zero,
        ).animate(reveal),
        child: Text(
          lines[index],
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 29,
            fontWeight: FontWeight.w800,
            height: 1.4,
            letterSpacing: -1.2,
            color: ink,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rise = CurvedAnimation(parent: logo, curve: Curves.easeInOutCubic);
    final appear = CurvedAnimation(parent: actions, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: ReverseAnimation(exit),
      child: Scaffold(
        backgroundColor: cream,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Logo and headline form one centered group. The headline slot
            // grows with the logo animation, which lifts the logo naturally
            // and keeps the two attached at any text size.
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: rise,
                    builder: (context, _) =>
                        BrandMark(size: 96 - (96 - logoEnd) * rise.value),
                  ),
                  SizeTransition(
                    sizeFactor: rise,
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                      child: Semantics(
                        label: lines.join(' '),
                        child: ExcludeSemantics(
                          child: Column(children: [fadeLine(0), fadeLine(1)]),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                minimum: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: FadeTransition(
                  opacity: appear,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, .25),
                      end: Offset.zero,
                    ).animate(appear),
                    child: IgnorePointer(
                      ignoring: busy || !ready,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AnimatedOpacity(
                              opacity: hint == null ? 0 : 1,
                              duration: const Duration(milliseconds: 200),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Text(
                                  hint ?? '',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                            // Placeholder until Sign in with Apple is built;
                            // the plugin's official button replaces it then.
                            Pressable(
                              child: FilledButton.icon(
                                key: const Key('start-apple'),
                                onPressed: () => setState(
                                  () => hint = 'Apple 로그인은 준비 중이에요.',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.black,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.apple, size: 22),
                                label: const Text('Apple로 로그인'),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Pressable(
                              child: OutlinedButton(
                                key: const Key('start-guest'),
                                onPressed: guest,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(48, 52),
                                  foregroundColor: ink,
                                  side: const BorderSide(color: line),
                                  backgroundColor: Colors.white.withValues(
                                    alpha: .6,
                                  ),
                                ),
                                child: const Text('게스트로 사용하기'),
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
          ],
        ),
      ),
    );
  }
}
