import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

import '../models/visitor_record.dart';

/// Persistent profile visitor tracking.
///
/// Existing calls to [recordVisit] remain compatible while visits are also
/// stored in Firebase Realtime Database.
///
/// Privacy rules are intentionally kept at the service layer:
/// - A visitor may choose anonymous mode.
/// - Anonymous visits are stored but should not reveal visitor identity.
/// - Premium visibility can be enforced by UI/business logic using
///   [canViewVisitorIdentity].
class VisitorService {
  VisitorService._();

  static final FirebaseDatabase _database = FirebaseDatabase.instance;

  static final Map<String, Map<String, VisitorRecord>> _visitors =
      <String, Map<String, VisitorRecord>>{};

  static final Map<String, StreamSubscription<DatabaseEvent>> _subscriptions =
      <String, StreamSubscription<DatabaseEvent>>{};

  static final Map<String, DateTime> _recentVisits =
      <String, DateTime>{};

  static final StreamController<String> _changes =
      StreamController<String>.broadcast();

  /// Emits the profile user ID whenever its visitor data changes.
  static Stream<String> get changes => _changes.stream;

  static DatabaseReference _profileRef(String profileUserId) {
    return _database.ref('profile_visits/$profileUserId');
  }

  /// Records a visit.
  ///
  /// This method intentionally remains synchronous for compatibility with
  /// existing profile UI calls. Firebase persistence happens in the background.
  static void recordVisit({
    required String profileUserId,
    required String visitorUserId,
    bool anonymous = false,
  }) {
    final profileId = profileUserId.trim();
    final visitorId = visitorUserId.trim();

    if (profileId.isEmpty || visitorId.isEmpty) {
      return;
    }

    if (profileId == visitorId) {
      return;
    }

    final now = DateTime.now();
    final dedupeKey = '$profileId:$visitorId';

    final previous = _recentVisits[dedupeKey];

    // Prevent noisy repeated writes while a profile is actively open.
    if (previous != null &&
        now.difference(previous) < const Duration(minutes: 5)) {
      return;
    }

    _recentVisits[dedupeKey] = now;

    _recentVisits.removeWhere(
      (_, timestamp) =>
          now.difference(timestamp) > const Duration(hours: 24),
    );

    final record = VisitorRecord(
      profileUserId: profileId,
      visitorUserId: visitorId,
      visitedAt: now,
      anonymous: anonymous,
    );

    _upsertLocal(record);

    _persist(record);
  }

  static Future<void> _persist(VisitorRecord record) async {
    try {
      await _profileRef(
        record.profileUserId,
      ).child(record.visitorUserId).set(record.toMap());
    } catch (_) {
      // Visitor tracking is intentionally best-effort.
      // A failed analytics-style write must never interrupt profile viewing.
    }
  }

  static void _upsertLocal(VisitorRecord record) {
    final profileVisitors = _visitors.putIfAbsent(
      record.profileUserId,
      () => <String, VisitorRecord>{},
    );

    profileVisitors[record.visitorUserId] = record;

    if (!_changes.isClosed) {
      _changes.add(record.profileUserId);
    }
  }

  /// Starts a live Firebase listener for a profile's visitors.
  static Future<void> watchProfile(String profileUserId) async {
    final profileId = profileUserId.trim();

    if (profileId.isEmpty || _subscriptions.containsKey(profileId)) {
      return;
    }

    final subscription = _profileRef(profileId).onValue.listen(
      (event) {
        final records = <String, VisitorRecord>{};
        final value = event.snapshot.value;

        if (value is Map) {
          final raw = Map<Object?, Object?>.from(value);

          for (final entry in raw.entries) {
            if (entry.value is! Map) {
              continue;
            }

            try {
              final map = Map<Object?, Object?>.from(entry.value as Map);

              final record = VisitorRecord.fromMap(
                entry.key.toString(),
                map,
              );

              if (record.profileUserId.isEmpty ||
                  record.visitorUserId.isEmpty) {
                continue;
              }

              records[record.visitorUserId] = record;
            } catch (_) {
              // Ignore malformed visitor records.
            }
          }
        }

        _visitors[profileId] = records;

        if (!_changes.isClosed) {
          _changes.add(profileId);
        }
      },
      onError: (_, _) {},
    );

    _subscriptions[profileId] = subscription;
  }

  /// Loads visitor data once without keeping a listener alive.
  static Future<List<VisitorRecord>> loadVisitorsFor(
    String profileUserId,
  ) async {
    final profileId = profileUserId.trim();

    if (profileId.isEmpty) {
      return const <VisitorRecord>[];
    }

    try {
      final snapshot = await _profileRef(profileId).get();
      final records = <String, VisitorRecord>{};

      if (snapshot.value is Map) {
        final raw = Map<Object?, Object?>.from(snapshot.value as Map);

        for (final entry in raw.entries) {
          if (entry.value is! Map) {
            continue;
          }

          try {
            final map = Map<Object?, Object?>.from(entry.value as Map);

            final record = VisitorRecord.fromMap(
              entry.key.toString(),
              map,
            );

            if (record.profileUserId.isEmpty ||
                record.visitorUserId.isEmpty) {
              continue;
            }

            records[record.visitorUserId] = record;
          } catch (_) {
            // Ignore malformed visitor records.
          }
        }
      }

      _visitors[profileId] = records;

      if (!_changes.isClosed) {
        _changes.add(profileId);
      }
    } catch (_) {
      // Keep any existing local cache when Firebase is unavailable.
    }

    return visitorRecordsFor(profileId);
  }

  /// Starts tracking the signed-in user's profile visitors.
  static Future<void> initializeCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    await watchProfile(user.uid);
  }

  /// Returns visitor records newest first.
  static List<VisitorRecord> visitorRecordsFor(String userId) {
    final records = List<VisitorRecord>.from(
      _visitors[userId]?.values ?? const <VisitorRecord>[],
    );

    records.sort(
      (a, b) => b.visitedAt.compareTo(a.visitedAt),
    );

    return List.unmodifiable(records);
  }

  /// Compatibility API returning visitor IDs.
  ///
  /// Anonymous visitors are excluded because their identity should not be
  /// exposed through this legacy identity-based API.
  static List<String> visitorsFor(String userId) {
    return List.unmodifiable(
      visitorRecordsFor(userId)
          .where((record) => !record.anonymous)
          .map((record) => record.visitorUserId)
          .toList(growable: false),
    );
  }

  static int countFor(String userId) {
    return _visitors[userId]?.length ?? 0;
  }

  static bool hasVisited({
    required String profileUserId,
    required String visitorUserId,
  }) {
    return _visitors[profileUserId]?.containsKey(visitorUserId) ?? false;
  }

  static VisitorRecord? latestVisitFor({
    required String profileUserId,
    required String visitorUserId,
  }) {
    return _visitors[profileUserId]?[visitorUserId];
  }

  /// Privacy/business-rule foundation.
  ///
  /// Normal users can see visitor counts, while visitor identity visibility
  /// can later be restricted to premium users.
  static bool canViewVisitorIdentity({
    required bool isPremium,
    required bool isProfileOwner,
  }) {
    return isProfileOwner && isPremium;
  }

  /// Returns records suitable for the viewer.
  ///
  /// If identity access is unavailable, anonymous placeholder records are
  /// returned without exposing visitor IDs.
  static List<VisitorRecord> visibleVisitorsFor({
    required String profileUserId,
    required bool isPremium,
    required bool isProfileOwner,
  }) {
    final records = visitorRecordsFor(profileUserId);

    if (canViewVisitorIdentity(
      isPremium: isPremium,
      isProfileOwner: isProfileOwner,
    )) {
      return records;
    }

    return List.unmodifiable(
      records.map(
        (record) => record.copyWith(
          visitorUserId: '',
          anonymous: true,
        ),
      ),
    );
  }

  /// Removes all persisted visitor information for a profile.
  ///
  /// This is intentionally explicit and should only be used by future
  /// account/privacy management flows.
  static Future<void> clear(String userId) async {
    final profileId = userId.trim();

    if (profileId.isEmpty) {
      return;
    }

    _visitors.remove(profileId);

    if (!_changes.isClosed) {
      _changes.add(profileId);
    }

    try {
      await _profileRef(profileId).remove();
    } catch (_) {}
  }

  /// Stops a live listener while retaining cached data.
  static Future<void> stopWatching(String profileUserId) async {
    final profileId = profileUserId.trim();

    final subscription = _subscriptions.remove(profileId);

    if (subscription != null) {
      await subscription.cancel();
    }
  }

  static Future<void> dispose() async {
    final subscriptions = _subscriptions.values.toList();

    _subscriptions.clear();

    for (final subscription in subscriptions) {
      await subscription.cancel();
    }

    _visitors.clear();
    _recentVisits.clear();

    if (!_changes.isClosed) {
      await _changes.close();
    }
  }
}
