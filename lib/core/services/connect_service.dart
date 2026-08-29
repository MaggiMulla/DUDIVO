import 'discovery_service.dart';
import '../models/discovery_preferences.dart';

enum ConnectRequestState { none, requested, cancelled, accepted, declined }

class ConnectCandidate {
  final String id;
  final String name;
  final int? age;
  final String? gender;
  final String? location;
  final double? distanceKm;
  final List<String> languages;
  final List<String> interests;
  final bool online;
  final bool availableForCalls;
  final String? bio;
  final String? avatarUrl;
  final int rating;
  final ConnectRequestState requestState;

  const ConnectCandidate({
    required this.id,
    required this.name,
    this.age,
    this.gender,
    this.location,
    this.distanceKm,
    this.languages = const [],
    this.interests = const [],
    this.online = false,
    this.availableForCalls = false,
    this.bio,
    this.avatarUrl,
    this.rating = 0,
    this.requestState = ConnectRequestState.none,
  });

  ConnectCandidate copyWith({
    ConnectRequestState? requestState,
  }) {
    return ConnectCandidate(
      id: id,
      name: name,
      age: age,
      gender: gender,
      location: location,
      distanceKm: distanceKm,
      languages: languages,
      interests: interests,
      online: online,
      availableForCalls: availableForCalls,
      bio: bio,
      avatarUrl: avatarUrl,
      rating: rating,
      requestState: requestState ?? this.requestState,
    );
  }
}

class ConnectService {
  ConnectService._();

  static final ConnectService instance = ConnectService._();

  final Map<String, ConnectCandidate> _candidates = {};

  List<ConnectCandidate> get candidates =>
      List.unmodifiable(_candidates.values);

  void addCandidate(ConnectCandidate candidate) {
    _candidates[candidate.id] = candidate;
  }

  void request(String id) {
    final candidate = _candidates[id];
    if (candidate == null) return;

    _candidates[id] = candidate.copyWith(
      requestState: ConnectRequestState.requested,
    );
  }

  void takeBackRequest(String id) {
    final candidate = _candidates[id];
    if (candidate == null) return;

    _candidates[id] = candidate.copyWith(
      requestState: ConnectRequestState.cancelled,
    );
  }

  void accept(String id) {
    final candidate = _candidates[id];
    if (candidate == null) return;

    _candidates[id] = candidate.copyWith(
      requestState: ConnectRequestState.accepted,
    );
  }

  void decline(String id) {
    final candidate = _candidates[id];
    if (candidate == null) return;

    _candidates[id] = candidate.copyWith(
      requestState: ConnectRequestState.declined,
    );
  }

  DiscoveryGender _genderForCandidate(String? value) {
    switch ((value ?? '').trim().toLowerCase()) {
      case 'male':
        return DiscoveryGender.male;

      case 'female':
        return DiscoveryGender.female;

      case 'nonbinary':
      case 'non-binary':
      case 'non binary':
        return DiscoveryGender.nonBinary;

      default:
        return DiscoveryGender.any;
    }
  }

  List<ConnectCandidate> filtered() {
    final discovery = DiscoveryService.instance;

    return candidates.where((candidate) {
      return discovery.matches(
        age: candidate.age,
        gender: _genderForCandidate(candidate.gender),
        location: candidate.location,
        distanceKm: candidate.distanceKm,
        languages: candidate.languages,
        interests: candidate.interests,
        online: candidate.online,
        availableForCalls: candidate.availableForCalls,
      );
    }).toList();
  }
}
