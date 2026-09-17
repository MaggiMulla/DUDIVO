import 'package:flutter/material.dart';

class OnboardingPage extends StatefulWidget {
  final VoidCallback onFinished;

  const OnboardingPage({
    super.key,
    required this.onFinished,
  });

  @override
  State<OnboardingPage> createState() =>
      _OnboardingPageState();
}

class _OnboardingPageState
    extends State<OnboardingPage> {
  final PageController _controller =
      PageController();

  int _page = 0;

  static const items = [
    (
      Icons.graphic_eq_rounded,
      'Meet people by voice',
      'Discover conversations, join voice spaces and make new connections without needing video.',
    ),
    (
      Icons.explore_rounded,
      'Explore your way',
      'Use random discovery or choose interests whenever you want more control over who you meet.',
    ),
    (
      Icons.chat_bubble_rounded,
      'Build real connections',
      'Talk, make friends and continue conversations through DUDIVO messages.',
    ),
    (
      Icons.shield_rounded,
      'Your safety matters',
      'Control your visibility, manage interactions and help keep DUDIVO welcoming for everyone.',
    ),
  ];

  void _next() {
    if (_page == items.length - 1) {
      widget.onFinished();
      return;
    }

    _controller.nextPage(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme =
        Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: items.length,
                onPageChanged: (value) {
                  setState(() {
                    _page = value;
                  });
                },
                itemBuilder: (context, index) {
                  final item = items[index];

                  return Padding(
                    padding:
                        const EdgeInsets.symmetric(
                      horizontal: 28,
                    ),
                    child: Column(
                      mainAxisAlignment:
                          MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 150,
                          height: 150,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                scheme.primary,
                                scheme.secondary,
                              ],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: scheme.primary
                                    .withValues(alpha: 0.22),
                                blurRadius: 35,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                          child: Icon(
                            item.$1,
                            size: 72,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 42),
                        Text(
                          item.$2,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                fontWeight:
                                    FontWeight.w900,
                              ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          item.$3,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyLarge
                              ?.copyWith(
                                height: 1.55,
                              ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(
                24,
                12,
                24,
                28,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children: List.generate(
                      items.length,
                      (index) {
                        final selected =
                            index == _page;

                        return AnimatedContainer(
                          duration:
                              const Duration(
                            milliseconds: 250,
                          ),
                          margin:
                              const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          width:
                              selected ? 24 : 8,
                          height: 8,
                          decoration:
                              BoxDecoration(
                            color: selected
                                ? scheme.primary
                                : scheme
                                    .outlineVariant,
                            borderRadius:
                                BorderRadius.circular(
                              20,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton(
                      onPressed: _next,
                      child: Text(
                        _page == items.length - 1
                            ? 'Get started'
                            : 'Continue',
                      ),
                    ),
                  ),
                  if (_page <
                      items.length - 1)
                    TextButton(
                      onPressed:
                          widget.onFinished,
                      child:
                          const Text('Skip'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
