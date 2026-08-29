import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/call_request.dart';
import '../../core/models/person.dart';
import '../call/voice_call_page.dart';

class MatchPage extends StatefulWidget {
  const MatchPage({super.key});

  @override
  State<MatchPage> createState() => _MatchPageState();
}

class _MatchPageState extends State<MatchPage>
    with SingleTickerProviderStateMixin {
  final AppRepository repository = AppRepository.instance;

  String? selectedLanguage;
  final Set<String> selectedInterests = <String>{};

  bool _matching = false;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  List<Person> get availablePeople {
    var people = repository.getPeople().where((person) {
      return person.id != AppRepository.currentUserId &&
          person.availableForCalls;
    }).toList();

    if (selectedLanguage != null) {
      people = people.where((person) {
        return person.language.toLowerCase() ==
            selectedLanguage!.toLowerCase();
      }).toList();
    }

    if (selectedInterests.isNotEmpty) {
      people = people.where((person) {
        return person.interests.any(selectedInterests.contains);
      }).toList();
    }

    return people;
  }

  List<String> get languages {
    final result = repository
        .getPeople()
        .map((person) => person.language.trim())
        .where((language) => language.isNotEmpty)
        .toSet()
        .toList();

    result.sort();
    return result;
  }

  List<String> get interests {
    final result = repository
        .getPeople()
        .expand((person) => person.interests)
        .map((interest) => interest.trim())
        .where((interest) => interest.isNotEmpty)
        .toSet()
        .toList();

    result.sort();
    return result;
  }

  bool get hasFilters =>
      selectedLanguage != null || selectedInterests.isNotEmpty;

  Future<void> startTalkNow() async {
    if (_matching) return;

    setState(() {
      _matching = true;
    });

    await Future<void>.delayed(const Duration(milliseconds: 900));

    if (!mounted) return;

    final people = availablePeople;

    setState(() {
      _matching = false;
    });

    if (people.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Nobody is available right now. Try again later or change your filters.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    final person = people.first;

    await sendCallRequest(person);
  }

  Future<void> sendCallRequest(Person person) async {
    try {
      final existing = repository.callRequests.where((request) {
        return request.fromUserId == AppRepository.currentUserId &&
            request.toUserId == person.id &&
            request.status == CallRequestStatus.pending;
      }).toList();

      if (existing.isNotEmpty) {
        if (!mounted) return;

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                'You already requested a call from ${person.name}.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );

        return;
      }

      await repository.sendCallRequest(person);

      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Call request sent to ${person.name}.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Unable to send the call request: $error',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> showFilters() async {
    String? temporaryLanguage = selectedLanguage;
    final temporaryInterests = <String>{...selectedInterests};

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Talk preferences',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                temporaryLanguage = null;
                                temporaryInterests.clear();
                              });
                            },
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Filters are optional. Leave them empty to meet anyone.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Language',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: temporaryLanguage,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Any language',
                        ),
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: Text('Any language'),
                          ),
                          ...languages.map(
                            (language) => DropdownMenuItem<String>(
                              value: language,
                              child: Text(language),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setSheetState(() {
                            temporaryLanguage = value;
                          });
                        },
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Interests',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (interests.isEmpty)
                        const Text('No interests available yet.')
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: interests.map(
                            (interest) {
                              final selected =
                                  temporaryInterests.contains(interest);

                              return FilterChip(
                                label: Text(interest),
                                selected: selected,
                                onSelected: (value) {
                                  setSheetState(() {
                                    if (value) {
                                      temporaryInterests.add(interest);
                                    } else {
                                      temporaryInterests.remove(interest);
                                    }
                                  });
                                },
                              );
                            },
                          ).toList(),
                        ),
                      const SizedBox(height: 30),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          onPressed: () {
                            setState(() {
                              selectedLanguage = temporaryLanguage;
                              selectedInterests
                                ..clear()
                                ..addAll(temporaryInterests);
                            });

                            Navigator.pop(sheetContext);
                          },
                          child: const Text('Apply preferences'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void clearFilters() {
    setState(() {
      selectedLanguage = null;
      selectedInterests.clear();
    });
  }

  void openCallRequests() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CallRequestsPage(),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final people = availablePeople;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Talk',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Call requests',
            onPressed: openCallRequests,
            icon: Badge(
              isLabelVisible:
                  repository.incomingCallRequests.isNotEmpty,
              label: Text(
                repository.incomingCallRequests.length.toString(),
              ),
              child: const Icon(Icons.call_received_rounded),
            ),
          ),
          IconButton(
            tooltip: 'Talk preferences',
            onPressed: showFilters,
            icon: Badge(
              isLabelVisible: hasFilters,
              child: const Icon(Icons.tune_rounded),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          _TalkHero(
            matching: _matching,
            pulseAnimation: _pulseController,
            hasFilters: hasFilters,
            onTalkNow: startTalkNow,
          ),
          const SizedBox(height: 24),
          if (hasFilters)
            _ActiveFilters(
              language: selectedLanguage,
              interests: selectedInterests.toList(),
              onClear: clearFilters,
            ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'People you can talk to',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (people.isNotEmpty)
                Text(
                  '${people.length} available',
                  style: theme.textTheme.bodyMedium,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (people.isEmpty)
            _NoPeopleCard(
              filtered: hasFilters,
              onFilters: showFilters,
              onClear: clearFilters,
            )
          else
            ...people.take(6).map(
              (person) => _PersonTalkTile(
                person: person,
                onCall: () => sendCallRequest(person),
              ),
            ),
        ],
      ),
    );
  }
}

class _TalkHero extends StatelessWidget {
  final bool matching;
  final bool hasFilters;
  final Animation<double> pulseAnimation;
  final VoidCallback onTalkNow;

  const _TalkHero({
    required this.matching,
    required this.hasFilters,
    required this.pulseAnimation,
    required this.onTalkNow,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.colorScheme.primaryContainer,
            theme.colorScheme.secondaryContainer,
          ],
        ),
      ),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: pulseAnimation,
            builder: (context, child) {
              final scale = matching
                  ? 1 + (pulseAnimation.value * .08)
                  : 1.0;

              return Transform.scale(
                scale: scale,
                child: child,
              );
            },
            child: Container(
              width: 94,
              height: 94,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.surface,
              ),
              child: Icon(
                matching
                    ? Icons.graphic_eq_rounded
                    : Icons.mic_rounded,
                size: 46,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            matching ? 'Finding someone...' : 'Talk to someone new',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            matching
                ? 'DUDIE is looking for a conversation partner.'
                : hasFilters
                    ? 'Your preferences are active. Tap Connect to find a match.'
                    : 'Meet someone, start a conversation, and make a new connection.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: FilledButton.icon(
              onPressed: matching ? null : onTalkNow,
              icon: Icon(
                matching
                    ? Icons.hourglass_top_rounded
                    : Icons.call_rounded,
              ),
              label: Text(
                matching ? 'Finding a match' : 'Connect',
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'You can change filters anytime',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ActiveFilters extends StatelessWidget {
  final String? language;
  final List<String> interests;
  final VoidCallback onClear;

  const _ActiveFilters({
    required this.language,
    required this.interests,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final values = <String>[
      ?language,
      ...interests,
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          children: [
            const Icon(Icons.filter_alt_outlined),
            const SizedBox(width: 10),
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: values
                    .map(
                      (value) => Chip(
                        label: Text(value),
                        visualDensity: VisualDensity.compact,
                      ),
                    )
                    .toList(),
              ),
            ),
            IconButton(
              tooltip: 'Clear filters',
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonTalkTile extends StatelessWidget {
  final Person person;
  final VoidCallback onCall;

  const _PersonTalkTile({
    required this.person,
    required this.onCall,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              child: Text(
                person.name.isEmpty
                    ? '?'
                    : person.name.substring(0, 1).toUpperCase(),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${person.status} • ${person.language}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (person.interests.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      person.interests.take(3).join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Request voice call',
              onPressed: onCall,
              icon: const Icon(Icons.call_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoPeopleCard extends StatelessWidget {
  final bool filtered;
  final VoidCallback onFilters;
  final VoidCallback onClear;

  const _NoPeopleCard({
    required this.filtered,
    required this.onFilters,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(
              Icons.people_outline_rounded,
              size: 52,
            ),
            const SizedBox(height: 14),
            Text(
              filtered
                  ? 'No one matches your preferences'
                  : 'Nobody is available right now',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              filtered
                  ? 'Try removing a filter and search again.'
                  : 'Check back soon or adjust your preferences.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            if (filtered)
              OutlinedButton(
                onPressed: onClear,
                child: const Text('Clear filters'),
              )
            else
              OutlinedButton(
                onPressed: onFilters,
                child: const Text('Choose preferences'),
              ),
          ],
        ),
      ),
    );
  }
}

class CallRequestsPage extends StatefulWidget {
  const CallRequestsPage({super.key});

  @override
  State<CallRequestsPage> createState() => _CallRequestsPageState();
}

class _CallRequestsPageState extends State<CallRequestsPage> {
  final AppRepository repository = AppRepository.instance;

  Future<void> respond(
    CallRequest request,
    bool accept,
  ) async {
    if (!accept) {
      await repository.declineCallRequest(request.id);

      if (!mounted) return;
      setState(() {});
      return;
    }

    await repository.acceptCallRequest(request.id);

    if (!mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VoiceCallPage(
          callId: request.id,
          localUserId: AppRepository.currentUserId,
          remoteUserId: request.fromUserId,
          remoteName: request.fromName,
          outgoing: false,
        ),
      ),
    );

    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final requests = repository.incomingCallRequests;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Call Requests'),
      ),
      body: requests.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'No pending call requests.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: requests.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final request = requests[index];

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              child: Icon(Icons.person_rounded),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    request.fromName,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(request.fromUsername),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'wants to start a voice conversation with you.',
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  respond(request, false);
                                },
                                child: const Text('Decline'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () {
                                  respond(request, true);
                                },
                                icon: const Icon(Icons.call_rounded),
                                label: const Text('Accept'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
