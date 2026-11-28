import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../config/backend_config.dart';

/// A club (website "Communities"). Lives in Firestore `communities`, managed by
/// the ClgJone server so join requests and approvals work the same on web + app.
class Club {
  final String id;
  final String name;
  final String description;
  final String category;
  final String creatorName;
  final int memberCount;
  final bool isMember;
  final bool isCreator;
  final bool hasRequested;
  final List<ClubRequester> pendingRequests;
  final String? roomIdField;

  Club({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.creatorName,
    required this.memberCount,
    required this.isMember,
    required this.isCreator,
    required this.hasRequested,
    required this.pendingRequests,
    this.roomIdField,
  });

  bool get canChat => isMember || isCreator;

  /// community_rooms/{id} for this club's chat - same key the website uses
  /// (roomId, else the name in lowercase with dashes, else the id).
  String get roomKey {
    if (roomIdField != null && roomIdField!.isNotEmpty) return roomIdField!;
    final slug = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    return slug.isNotEmpty ? slug : id;
  }

  factory Club.fromJson(Map<String, dynamic> j) {
    final creator = j['creator'];
    return Club(
      id: (j['_id'] ?? j['id'] ?? '').toString(),
      name: (j['name'] ?? 'Club').toString(),
      description: (j['description'] ?? '').toString(),
      category: (j['category'] ?? 'General').toString(),
      creatorName: creator is Map ? (creator['name'] ?? '').toString() : '',
      memberCount: (j['memberCount'] is num) ? (j['memberCount'] as num).toInt() : 1,
      isMember: j['isMember'] == true,
      isCreator: j['isCreator'] == true,
      hasRequested: j['hasRequested'] == true,
      pendingRequests: (j['pendingRequests'] is List)
          ? (j['pendingRequests'] as List)
              .whereType<Map>()
              .map((r) => ClubRequester.fromJson(Map<String, dynamic>.from(r)))
              .toList()
          : const [],
      roomIdField: j['roomId']?.toString(),
    );
  }
}

class ClubRequester {
  final String uid;
  final String name;
  final String avatarUrl;

  ClubRequester({required this.uid, required this.name, required this.avatarUrl});

  factory ClubRequester.fromJson(Map<String, dynamic> j) => ClubRequester(
        uid: (j['uid'] ?? j['_id'] ?? '').toString(),
        name: (j['name'] ?? 'Student').toString(),
        avatarUrl: (j['profileImage'] ?? j['photoURL'] ?? '').toString(),
      );
}

class ClubsService {
  // The free Render server can take ~50s to wake up
  static const Duration _timeout = Duration(seconds: 75);

  Uri _uri(String path) => Uri.parse('${ClgJoneApiConfig.baseUrl}$path');

  Future<Map<String, String>> _headers() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw Exception('Please log in again');
    return {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};
  }

  Map<String, dynamic> _decode(http.Response res) {
    final body = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(res.body);
    final map = body is Map<String, dynamic> ? body : <String, dynamic>{};
    if (res.statusCode >= 400) {
      throw Exception(map['message'] ?? 'Request failed (${res.statusCode})');
    }
    return map;
  }

  Future<List<Club>> getClubs() async {
    final res = await http.get(_uri('/api/communities'), headers: await _headers()).timeout(_timeout);
    final list = _decode(res)['communities'];
    return list is List
        ? list.whereType<Map>().map((m) => Club.fromJson(Map<String, dynamic>.from(m))).toList()
        : <Club>[];
  }

  Future<String> _post(String path, [Map<String, dynamic>? body]) async {
    final res = await http
        .post(_uri(path), headers: await _headers(), body: jsonEncode(body ?? {}))
        .timeout(_timeout);
    return (_decode(res)['message'] ?? 'Done').toString();
  }

  /// Send a join request (the creator approves it)
  Future<String> requestToJoin(String clubId) => _post('/api/communities/$clubId/join');

  /// Leave the club, or cancel my pending request
  Future<String> leaveOrCancel(String clubId) => _post('/api/communities/$clubId/leave');

  Future<String> approve(String clubId, String userId) =>
      _post('/api/communities/$clubId/requests/$userId/approve');

  Future<String> reject(String clubId, String userId) =>
      _post('/api/communities/$clubId/requests/$userId/reject');

  Future<String> createClub({
    required String name,
    required String description,
    required String category,
  }) =>
      _post('/api/communities', {'name': name, 'description': description, 'category': category});
}
