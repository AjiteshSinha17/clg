import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/backend_config.dart';

/// One live event from the ClgJone server feed (/api/events/live), which
/// collects Unstop, Devpost and Codeforces. Same data the website shows.
class LiveEvent {
  final String id;
  final String source;
  final String category; // Hackathon | Competition | Quiz | Workshop | Coding Contest
  final String title;
  final String organizer;
  final String logo;
  final String url;
  final String mode; // online | offline | hybrid
  final String city;
  final String state;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? deadline;
  final String prize;
  final List<String> tags;
  final String status; // OPEN | CLOSING_SOON | UPCOMING

  LiveEvent({
    required this.id,
    required this.source,
    required this.category,
    required this.title,
    required this.organizer,
    required this.logo,
    required this.url,
    required this.mode,
    required this.city,
    required this.state,
    required this.startDate,
    required this.endDate,
    required this.deadline,
    required this.prize,
    required this.tags,
    required this.status,
  });

  static DateTime? _date(dynamic v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

  factory LiveEvent.fromJson(Map<String, dynamic> j) => LiveEvent(
        id: (j['id'] ?? '').toString(),
        source: (j['source'] ?? '').toString(),
        category: (j['category'] ?? 'Event').toString(),
        title: (j['title'] ?? '').toString(),
        organizer: (j['organizer'] ?? '').toString(),
        logo: (j['logo'] ?? '').toString(),
        url: (j['url'] ?? '').toString(),
        mode: (j['mode'] ?? 'online').toString(),
        city: (j['city'] ?? '').toString(),
        state: (j['state'] ?? '').toString(),
        startDate: _date(j['startDate']),
        endDate: _date(j['endDate']),
        deadline: _date(j['deadline']),
        prize: (j['prize'] ?? '').toString(),
        tags: (j['tags'] is List) ? (j['tags'] as List).map((e) => e.toString()).toList() : const [],
        status: (j['status'] ?? 'OPEN').toString(),
      );
}

class LiveEventsService {
  // The free Render server can take ~50s to wake up
  static const Duration _timeout = Duration(seconds: 75);

  Future<List<LiveEvent>> fetchEvents() async {
    final res = await http
        .get(Uri.parse('${ClgJoneApiConfig.baseUrl}/api/events/live'))
        .timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception('Could not load events (${res.statusCode})');
    }
    final body = jsonDecode(res.body);
    final list = body is Map ? body['events'] : null;
    if (list is! List) return [];
    return list
        .whereType<Map>()
        .map((m) => LiveEvent.fromJson(Map<String, dynamic>.from(m)))
        .where((e) => e.title.isNotEmpty)
        .toList();
  }
}
