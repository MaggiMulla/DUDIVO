import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/community_topic.dart';
import '../models/user_profile.dart';

class PublicLinkService {
  PublicLinkService._();

  static final PublicLinkService instance = PublicLinkService._();

  static const String _baseUrl =
      'https://us-central1-dudivo.cloudfunctions.net/publicLinks';

  final http.Client _client = http.Client();

  Uri _uri(String path) => Uri.parse('$_baseUrl/$path');

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = false,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
    };

    if (authenticated) {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw StateError('Sign in to share this link.');
      final token = await user.getIdToken();
      if (token == null || token.isEmpty) {
        throw StateError('Could not verify your DUDIVO account.');
      }
      headers['Authorization'] = 'Bearer $token';
    }

    final uri = _uri(path);
    final response = method == 'GET'
        ? await _client
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 15))
        : await _client
              .post(
                uri,
                headers: headers,
                body: jsonEncode(body ?? const <String, dynamic>{}),
              )
              .timeout(const Duration(seconds: 15));

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      decoded = null;
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded is Map ? decoded['error']?.toString() : null;
      throw Exception(
        message?.isNotEmpty == true
            ? message
            : 'The DUDIVO link service could not complete the request.',
      );
    }

    if (decoded is! Map) {
      throw const FormatException('Invalid response from DUDIVO link service.');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Future<bool> getCurrentProfileDiscoverability() async {
    final result = await _request(
      'GET',
      'profile-privacy',
      authenticated: true,
    );
    return result['discoverable'] == true;
  }

  Future<String> publishCurrentProfile({required bool discoverable}) async {
    final result = await _request(
      'POST',
      'profile-privacy',
      body: {'discoverable': discoverable},
      authenticated: true,
    );
    final code = result['profileCode']?.toString().trim() ?? '';
    if (code.isEmpty) throw StateError('No profile link code was returned.');
    return code;
  }

  Future<String?> getPublicProfileCode(String userId) async {
    final id = userId.trim();
    if (id.isEmpty) return null;
    try {
      final result = await _request(
        'GET',
        'profile-by-user/${Uri.encodeComponent(id)}',
      );
      final code = result['profileCode']?.toString().trim();
      return code == null || code.isEmpty ? null : code;
    } catch (error) {
      debugPrint('DUDIVO profile link lookup failed: $error');
      return null;
    }
  }

  Future<UserProfile?> getProfileByUserId(String userId) async {
    final id = userId.trim();
    if (id.isEmpty) return null;

    final result = await _request(
      'GET',
      'profile-user/${Uri.encodeComponent(id)}',
      authenticated: true,
    );

    final resolvedId = result['userId']?.toString() ?? '';
    if (resolvedId.isEmpty) return null;
    return UserProfile.fromMap(resolvedId, result);
  }

  Future<UserProfile?> resolveProfile(String code) async {
    final normalized = code.trim();
    if (normalized.isEmpty) return null;
    final result = await _request(
      'GET',
      'profile/${Uri.encodeComponent(normalized)}',
    );
    final userId = result['userId']?.toString() ?? '';
    if (userId.isEmpty) return null;
    return UserProfile.fromMap(userId, result);
  }

  Future<String> publishPost(CommunityTopic topic) async {
    final result = await _request(
      'POST',
      'post-publish',
      authenticated: true,
      body: {
        'postId': topic.id,
        'title': topic.title,
        'content': topic.content,
        'createdAt': topic.createdAt.millisecondsSinceEpoch,
      },
    );
    final code = result['shareCode']?.toString().trim() ?? '';
    if (code.isEmpty) throw StateError('No post link code was returned.');
    return code;
  }

  Future<CommunityTopic?> resolvePost(String code) async {
    final normalized = code.trim();
    if (normalized.isEmpty) return null;

    final result = await _request(
      'GET',
      'post/${Uri.encodeComponent(normalized)}',
    );

    final id = result['id']?.toString() ?? '';
    final creatorId = result['creatorId']?.toString() ?? '';
    final content = result['content']?.toString() ?? '';
    if (id.isEmpty || creatorId.isEmpty || content.isEmpty) return null;

    final createdAtValue = result['createdAt'];
    final createdAt = DateTime.fromMillisecondsSinceEpoch(
      createdAtValue is num ? createdAtValue.toInt() : 0,
    );

    // Shared links currently expose text-only post details.
    // Comments remain disabled until their access rules are cloud-backed.
    return CommunityTopic(
      id: id,
      creatorId: creatorId,
      title: result['title']?.toString() ?? 'Conversation',
      shareCode: result['shareCode']?.toString(),
      content: content,
      createdAt: createdAt,
      commentsDisabled: true,
    );
  }

  Future<void> updatePublishedPost({
    required String postId,
    required String title,
    required String content,
  }) async {
    await _request(
      'POST',
      'post-update',
      authenticated: true,
      body: {'postId': postId, 'title': title, 'content': content},
    );
  }

  Future<void> deletePublishedPost(String postId) async {
    await _request(
      'POST',
      'post-delete',
      authenticated: true,
      body: {'postId': postId},
    );
  }
}
