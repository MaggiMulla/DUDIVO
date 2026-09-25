import 'dart:async';
import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/models/call_request.dart';
import '../../core/services/call_request_service.dart';
import '../../core/services/safety_service.dart';
import '../../core/models/person.dart';
import '../call/voice_call_page.dart';

class MatchPage extends StatefulWidget {
  const MatchPage({super.key});

  @override
  State<MatchPage> createState() => _MatchPageState();
}

class _MatchPageState extends State<MatchPage> {
  final AppRepository repository = AppRepository.instance;

  List<Person> get _allAvailablePeople {
    return repository.getPeople().where((person) {
      return person.id != AppRepository.currentUserId &&
          person.availableForCalls;
    }).toList();
  }

  List<Person> get _connectedPeople {
    final conversations = repository.getConversations();

    final dmIds = conversations
        .where(
          (conversation) =>
              conversation.id != 'conversation-dudie' &&
              conversation.personId.trim().isNotEmpty,
        )
        .map((conversation) => conversation.personId)
        .toSet();

    final echoIds = <String>{};

    for (final echo in repository.echoes) {
      if (echo.fromUserId == AppRepository.currentUserId) {
        echoIds.add(echo.toUserId);
      }

      if (echo.toUserId == AppRepository.currentUserId) {
        echoIds.add(echo.fromUserId);
      }
    }

    final connectedIds = <String>{...dmIds, ...echoIds};

    return _allAvailablePeople
        .where((person) => connectedIds.contains(person.id))
        .toList();
  }

  Future<void> _sendCallRequest(Person person) async {
    final localUserId = AppRepository.currentUserId;

    if (!SafetyService.instance.canInteract(
      firstUserId: localUserId,
      secondUserId: person.id,
    )) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'You cannot request a call because one of these users has been blocked.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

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

      // AppRepository creates the local cache entry and publishes exactly
      // once to Firebase. Firebase is the cross-device source of truth.
      final request = await repository.sendCallRequest(person);

      if (!mounted) return;

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VoiceCallPage(
            callId: request.id,
            localUserId: AppRepository.currentUserId,
            remoteUserId: person.id,
            remoteName: person.name,
            outgoing: true,
            waitForAcceptance: true,
          ),
        ),
      );

      if (!mounted) return;
      setState(() {});
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Unable to send the call request: $error'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  void _openCallRequests() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const CallRequestsPage()))
        .then((_) {
          if (mounted) {
            setState(() {});
          }
        });
  }

  void _openConnectBrowser() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => ConnectBrowserPage(
              people: _allAvailablePeople,
              onRequestCall: _sendCallRequest,
            ),
          ),
        )
        .then((_) {
          if (mounted) {
            setState(() {});
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    final people = _connectedPeople;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Calls',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Call requests',
            onPressed: _openCallRequests,
            icon: Badge(
              isLabelVisible: repository.incomingCallRequests.isNotEmpty,
              label: Text(repository.incomingCallRequests.length.toString()),
              child: const Icon(Icons.call_received_rounded),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _CallsConnectCard(
            availableCount: _allAvailablePeople.length,
            onTap: _openConnectBrowser,
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'People you can talk to',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
              ),
              if (people.isNotEmpty)
                Text(
                  '${people.length} connected',
                  style: TextStyle(
                    color: scheme.onSurface.withValues(alpha: .58),
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'People from your conversations and Fav Of connections.',
            style: TextStyle(color: scheme.onSurface.withValues(alpha: .58)),
          ),
          const SizedBox(height: 14),
          if (people.isEmpty)
            _CallsEmptyState(onConnect: _openConnectBrowser)
          else
            ...people.map(
              (person) => _CallsPersonTile(
                person: person,
                onCall: () => _sendCallRequest(person),
              ),
            ),
          const SizedBox(height: 28),
          _CallsTipCard(onTap: _openConnectBrowser),
        ],
      ),
    );
  }
}

// ============================================================
// CONNECT BROWSER
// ============================================================

class ConnectBrowserPage extends StatefulWidget {
  final List<Person> people;
  final Future<void> Function(Person person) onRequestCall;

  const ConnectBrowserPage({
    super.key,
    required this.people,
    required this.onRequestCall,
  });

  @override
  State<ConnectBrowserPage> createState() => _ConnectBrowserPageState();
}

class _ConnectBrowserPageState extends State<ConnectBrowserPage> {
  late final PageController _pageController;

  String? selectedLanguage;
  final Set<String> selectedInterests = <String>{};

  int currentIndex = 0;

  @override
  void initState() {
    super.initState();

    _pageController = PageController(viewportFraction: .91);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  List<Person> get filteredPeople {
    var people = List<Person>.from(widget.people);

    if (selectedLanguage != null) {
      people = people.where((person) {
        return person.language.toLowerCase() == selectedLanguage!.toLowerCase();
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
    final values = widget.people
        .map((person) => person.language.trim())
        .where((language) => language.isNotEmpty)
        .toSet()
        .toList();

    values.sort();

    return values;
  }

  List<String> get interests {
    final values = widget.people
        .expand((person) => person.interests)
        .map((interest) => interest.trim())
        .where((interest) => interest.isNotEmpty)
        .toSet()
        .toList();

    values.sort();

    return values;
  }

  bool get hasFilters {
    return selectedLanguage != null || selectedInterests.isNotEmpty;
  }

  void clearFilters() {
    setState(() {
      selectedLanguage = null;
      selectedInterests.clear();
      currentIndex = 0;
    });

    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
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
                              'Connect preferences',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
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
                      const Text(
                        'Filters are optional. Browse everyone or narrow down who you want to meet.',
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Language',
                        style: TextStyle(fontWeight: FontWeight.w800),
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
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: interests.map((interest) {
                          return FilterChip(
                            label: Text(interest),
                            selected: temporaryInterests.contains(interest),
                            onSelected: (selected) {
                              setSheetState(() {
                                if (selected) {
                                  temporaryInterests.add(interest);
                                } else {
                                  temporaryInterests.remove(interest);
                                }
                              });
                            },
                          );
                        }).toList(),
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

                              currentIndex = 0;
                            });

                            Navigator.pop(sheetContext);

                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (_pageController.hasClients) {
                                _pageController.jumpToPage(0);
                              }
                            });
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

  @override
  Widget build(BuildContext context) {
    final people = filteredPeople;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Connect',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Preferences',
            onPressed: showFilters,
            icon: Badge(
              isLabelVisible: hasFilters,
              child: const Icon(Icons.tune_rounded),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: people.isEmpty
          ? _ConnectEmptyState(filtered: hasFilters, onClear: clearFilters)
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          hasFilters
                              ? 'Matches for your preferences'
                              : 'Discover someone new',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text(
                        '${currentIndex + 1}/${people.length}',
                        style: TextStyle(
                          color: scheme.onSurface.withValues(alpha: .58),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: people.length,
                    onPageChanged: (index) {
                      setState(() {
                        currentIndex = index;
                      });
                    },
                    itemBuilder: (context, index) {
                      final person = people[index];

                      return _ConnectPersonCard(
                        person: person,
                        onCall: () async {
                          await widget.onRequestCall(person);

                          if (mounted) {
                            setState(() {});
                          }
                        },
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
                  child: Text(
                    'Swipe to explore more people',
                    style: TextStyle(
                      color: scheme.onSurface.withValues(alpha: .52),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

// ============================================================
// MAIN CALLS UI
// ============================================================

class _CallsConnectCard extends StatelessWidget {
  final int availableCount;
  final VoidCallback onTap;

  const _CallsConnectCard({required this.availableCount, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.primary,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.mic_rounded,
                      color: Colors.white,
                      size: 29,
                    ),
                  ),
                  const Spacer(),
                  if (availableCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '$availableCount available',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              const Text(
                'Find your next conversation',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                'Browse people and connect through voice.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .82),
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 22),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: scheme.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 13,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Connect',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                      SizedBox(width: 8),
                      Icon(Icons.arrow_forward_rounded),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CallsPersonTile extends StatelessWidget {
  final Person person;
  final VoidCallback onCall;

  const _CallsPersonTile({required this.person, required this.onCall});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Stack(
              children: [
                CircleAvatar(
                  radius: 29,
                  child: Text(
                    person.name.isEmpty ? '?' : person.name[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 1,
                  child: Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      color: person.availableForCalls
                          ? Colors.green
                          : Colors.grey,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context).cardColor,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name.isEmpty ? 'Someone' : person.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(
                        Icons.star_rounded,
                        size: 16,
                        color: Colors.amber.shade700,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        person.rating.toStringAsFixed(1),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          person.status,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface.withValues(alpha: .55),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (person.interests.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      person.interests.take(2).join(' • '),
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

class _CallsEmptyState extends StatelessWidget {
  final VoidCallback onConnect;

  const _CallsEmptyState({required this.onConnect});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const Icon(Icons.forum_outlined, size: 54),
            const SizedBox(height: 14),
            const Text(
              'No connected people yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 7),
            const Text(
              'People you message or connect with through Fav Of will appear here.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onConnect,
              icon: const Icon(Icons.person_search_rounded),
              label: const Text('Explore people'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CallsTipCard extends StatelessWidget {
  final VoidCallback onTap;

  const _CallsTipCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Material(
      color: scheme.secondaryContainer.withValues(alpha: .45),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: scheme.secondaryContainer,
                child: Icon(
                  Icons.explore_rounded,
                  color: scheme.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Want to meet someone new?',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 3),
                    Text('Browse available people and start a new connection.'),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// CONNECT BROWSER CARDS
// ============================================================

class _ConnectPersonCard extends StatelessWidget {
  final Person person;
  final Future<void> Function() onCall;

  const _ConnectPersonCard({required this.person, required this.onCall});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Card(
        elevation: 1,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 58,
                    child: Text(
                      person.name.isEmpty ? '?' : person.name[0].toUpperCase(),
                      style: const TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 2,
                    bottom: 3,
                    child: Container(
                      width: 21,
                      height: 21,
                      decoration: BoxDecoration(
                        color: person.availableForCalls
                            ? Colors.green
                            : Colors.grey,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).cardColor,
                          width: 3,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                person.name.isEmpty ? 'Someone interesting' : person.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.star_rounded,
                    color: Colors.amber.shade700,
                    size: 21,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    person.rating.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    person.language,
                    style: TextStyle(
                      color: scheme.onSurface.withValues(alpha: .62),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                person.bio.isEmpty
                    ? 'Ready for an interesting conversation.'
                    : person.bio,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 22),
              if (person.interests.isNotEmpty)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: person.interests
                      .take(5)
                      .map((interest) => Chip(label: Text(interest)))
                      .toList(),
                ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton.icon(
                  onPressed: () async {
                    await onCall();
                  },
                  icon: const Icon(Icons.call_rounded),
                  label: const Text('Request a call'),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                person.availableForCalls
                    ? 'Available for voice conversations'
                    : 'Currently unavailable',
                style: TextStyle(
                  color: person.availableForCalls
                      ? Colors.green
                      : scheme.onSurface.withValues(alpha: .55),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConnectEmptyState extends StatelessWidget {
  final bool filtered;
  final VoidCallback onClear;

  const _ConnectEmptyState({required this.filtered, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.people_outline_rounded, size: 60),
            const SizedBox(height: 16),
            Text(
              filtered
                  ? 'No people match your preferences'
                  : 'Nobody is available right now',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              filtered
                  ? 'Try removing some filters.'
                  : 'Check back again later.',
              textAlign: TextAlign.center,
            ),
            if (filtered) ...[
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: onClear,
                child: const Text('Clear filters'),
              ),
            ],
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

  StreamSubscription<List<CallRequest>>? _requestsSubscription;
  List<CallRequest> _requests = const <CallRequest>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();

    _requestsSubscription = CallRequestService.instance
        .incomingRequests(AppRepository.currentUserId)
        .listen(
          (requests) {
            if (!mounted) return;

            setState(() {
              _requests = requests;
              _loading = false;
            });
          },
          onError: (_) {
            if (!mounted) return;

            setState(() {
              _loading = false;
            });
          },
        );
  }

  @override
  void dispose() {
    _requestsSubscription?.cancel();
    super.dispose();
  }

  Future<void> respond(CallRequest request, bool accept) async {
    try {
      if (!accept) {
        final declined = await CallRequestService.instance.decline(request.id);

        if (!mounted) return;

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                declined
                    ? 'Call request declined.'
                    : 'This call request was already handled.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );

        return;
      }

      // Re-read before transitioning because another listener/device may
      // have already handled the request while this screen was open.
      final latest = await CallRequestService.instance.getRequest(request.id);

      if (latest == null ||
          latest.status != CallRequestStatus.pending ||
          latest.toUserId != AppRepository.currentUserId) {
        if (!mounted) return;

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('This call request is no longer available.'),
              behavior: SnackBarBehavior.floating,
            ),
          );

        return;
      }

      final accepted = await CallRequestService.instance.accept(request.id);

      if (!accepted) {
        if (!mounted) return;

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('This call request was already handled.'),
              behavior: SnackBarBehavior.floating,
            ),
          );

        return;
      }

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
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Unable to respond to the call request: $error'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final requests = _requests;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Call requests',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : requests.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.call_received_outlined, size: 58),
                    SizedBox(height: 16),
                    Text(
                      'No call requests',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'When someone wants to talk with you, '
                      'their request will appear here.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              itemCount: requests.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final request = requests[index];

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 25,
                          child: Text(
                            request.fromName.isEmpty
                                ? '?'
                                : request.fromName[0].toUpperCase(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                request.fromName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Would like to start a voice conversation',
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Decline',
                          onPressed: () => respond(request, false),
                          icon: const Icon(Icons.close_rounded),
                        ),
                        const SizedBox(width: 4),
                        IconButton.filled(
                          tooltip: 'Accept',
                          onPressed: () => respond(request, true),
                          icon: const Icon(Icons.call_rounded),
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
