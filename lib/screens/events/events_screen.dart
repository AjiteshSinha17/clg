import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/theme.dart';
import '../../services/live_events_service.dart';
import '../../state/theme_provider.dart';

class HackathonEvent {
  final String id;
  final String title;
  final String organizer;
  final String state;
  final String mode;
  final String status;
  final String startDate;
  final String endDate;
  final String regDeadline;
  final String prizePool;
  final String themeTopic;
  final List<String> tags;
  final String location;
  final String teamSize;
  final String contactEmail;
  final String contactPhone;
  final String websiteUrl;
  final String description;

  /// Short date shown on the card (e.g. "Reg. by 25 Dec")
  final String cardDate;

  const HackathonEvent({
    required this.id,
    required this.title,
    required this.organizer,
    required this.state,
    required this.mode,
    required this.status,
    required this.startDate,
    required this.endDate,
    required this.regDeadline,
    required this.prizePool,
    required this.themeTopic,
    required this.tags,
    required this.location,
    required this.teamSize,
    required this.contactEmail,
    required this.contactPhone,
    required this.websiteUrl,
    required this.description,
    this.cardDate = '',
  });

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static String _fmt(DateTime? d, {bool time = false}) {
    if (d == null) return 'See website';
    final date = '${_months[d.month - 1]} ${d.day}, ${d.year}';
    if (!time) return date;
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '$date - $h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  /// Live event (Unstop / Devpost / Codeforces) in the shape this screen uses
  factory HackathonEvent.fromLive(LiveEvent e) {
    final online = e.mode == 'online';
    final state = online ? 'Remote / Online' : (e.state.isEmpty ? 'Other' : e.state);
    final place = online ? 'Online' : [e.city, e.state].where((x) => x.isNotEmpty).join(', ');
    final status = e.status == 'CLOSING_SOON' ? 'CLOSING SOON' : e.status;
    final isContest = e.category == 'Coding Contest';
    final dl = e.deadline;
    return HackathonEvent(
      id: e.id,
      title: e.title,
      organizer: e.organizer,
      state: state,
      mode: online ? 'Online' : (e.mode == 'hybrid' ? 'Hybrid' : 'Offline'),
      status: status,
      startDate: _fmt(e.startDate, time: true),
      endDate: _fmt(e.endDate, time: true),
      regDeadline: _fmt(dl),
      prizePool: e.prize.isEmpty ? 'See website' : e.prize,
      themeTopic: '${e.category} • via ${e.source}',
      tags: e.tags,
      location: place.isEmpty ? 'See website' : place,
      teamSize: 'See website',
      contactEmail: '',
      contactPhone: '',
      websiteUrl: e.url,
      description: '${e.title} by ${e.organizer}. '
          '${isContest ? 'Starts' : 'Registration closes'} on ${_fmt(dl)}. '
          'Full details and registration are on ${e.source}.',
      cardDate: dl == null ? '' : '${isContest ? 'Starts' : 'Reg. by'} ${dl.day} ${_months[dl.month - 1]}',
    );
  }
}

class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  String _selectedStatus = 'ALL';
  String _selectedState = 'All India';

  String _selectedCategory = 'All';
  List<HackathonEvent> _events = [];
  bool _loading = true;
  String? _error;
  final LiveEventsService _liveEvents = LiveEventsService();

  static const List<String> _categories = [
    'All',
    'Hackathon',
    'Competition',
    'Quiz',
    'Workshop',
    'Coding Contest',
  ];

  // Live college events (Unstop, Devpost, Codeforces) via the ClgJone server
  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    setState(() {
      _loading = _events.isEmpty;
      _error = null;
    });
    try {
      final live = await _liveEvents.fetchEvents();
      if (!mounted) return;
      setState(() {
        _events = live.map(HackathonEvent.fromLive).toList();
        _categoryOf
          ..clear()
          ..addEntries(live.map((e) => MapEntry(e.id, e.category)));
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  final Map<String, String> _categoryOf = {};

  /// State chips come from the events themselves
  List<String> get _indianStates {
    final states = _events
        .map((e) => e.state)
        .where((st) => st != 'Remote / Online' && st != 'Other')
        .toSet()
        .toList()
      ..sort();
    return ['All India', 'Remote / Online', ...states];
  }

  List<HackathonEvent> get _filteredEvents {
    return _events.where((e) {
      if (_selectedStatus != 'ALL' && e.status != _selectedStatus) {
        return false;
      }
      if (_selectedCategory != 'All' && _categoryOf[e.id] != _selectedCategory) {
        return false;
      }
      if (_selectedState != 'All India') {
        if (e.state != _selectedState && e.mode != _selectedState) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  void _showEventDetailModal(HackathonEvent event, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: AppTheme.liquidGlassDecoration(
            isDark: isDark,
            radius: 32,
          ).copyWith(
            color: isDark ? AppTheme.darkContainer : AppTheme.lightSurface,
          ),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: (isDark
                                  ? AppTheme.darkPrimary
                                  : (event.status == 'OPEN'
                                      ? AppTheme.oliveGreen
                                      : const Color(0xFF18D8D0)))
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark
                                ? AppTheme.darkPrimary
                                : (event.status == 'OPEN'
                                    ? AppTheme.oliveGreen
                                    : const Color(0xFF18D8D0)),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          event.status,
                          style: TextStyle(
                            color: isDark
                                ? AppTheme.darkPrimary
                                : (event.status == 'OPEN'
                                    ? AppTheme.deepOlive
                                    : AppTheme.lightPrimary),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          color: isDark
                              ? AppTheme.darkOnSurface
                              : AppTheme.lightOnSurface,
                        ),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Text(
                    event.title,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: isDark
                          ? AppTheme.darkOnSurface
                          : AppTheme.lightOnSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.corporate_fare_rounded,
                        size: 16,
                        color: isDark
                            ? AppTheme.darkPrimary
                            : AppTheme.lightPrimary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          event.organizer,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppTheme.darkOnSurfaceVariant
                                : AppTheme.lightOnSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  Row(
                    children: [
                      Expanded(
                        child: _buildDetailTile(
                          isDark,
                          Icons.emoji_events_rounded,
                          'Prize Pool',
                          event.prizePool,
                          const Color(0xFFFFD700),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildDetailTile(
                          isDark,
                          Icons.groups_rounded,
                          'Team Size',
                          event.teamSize,
                          isDark
                              ? AppTheme.darkPrimary
                              : AppTheme.lightPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildDetailTile(
                          isDark,
                          Icons.location_on_rounded,
                          'State / Mode',
                          event.state == 'Remote / Online' ? 'Online' : '${event.state} (${event.mode})',
                          const Color(0xFF1769D5),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildDetailTile(
                          isDark,
                          Icons.hourglass_bottom_rounded,
                          'Deadline',
                          event.regDeadline,
                          const Color(0xFFFF5252),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  Text(
                    'Dates & Timeline',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? AppTheme.darkOnSurface
                          : AppTheme.lightOnSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E2036)
                          : const Color(0xFFE6F5F3),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF4EF5EC).withValues(alpha: 0.15)
                            : const Color(0xFF18D8D0).withValues(alpha: 0.2),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.play_circle_fill_rounded,
                              color: Color(0xFF00E676),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Start: ',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: isDark
                                    ? AppTheme.darkOnSurface
                                    : AppTheme.lightOnSurface,
                              ),
                            ),
                            Text(
                              event.startDate,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? AppTheme.darkOnSurfaceVariant
                                    : AppTheme.lightOnSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              Icons.stop_circle_rounded,
                              color: Color(0xFFFF5252),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'End: ',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: isDark
                                    ? AppTheme.darkOnSurface
                                    : AppTheme.lightOnSurface,
                              ),
                            ),
                            Text(
                              event.endDate,
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? AppTheme.darkOnSurfaceVariant
                                    : AppTheme.lightOnSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'Topic & Themes',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? AppTheme.darkOnSurface
                          : AppTheme.lightOnSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    event.themeTopic,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: isDark
                          ? AppTheme.darkOnSurfaceVariant
                          : AppTheme.lightOnSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: event.tags
                        .map(
                          (t) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: (isDark
                                      ? AppTheme.darkPrimary
                                      : (event.status == 'OPEN'
                                          ? AppTheme.oliveGreen
                                          : const Color(0xFF18D8D0)))
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isDark
                                    ? AppTheme.darkPrimary
                                    : (event.status == 'OPEN'
                                        ? AppTheme.oliveGreen
                                        : const Color(0xFF18D8D0)),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              t,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? AppTheme.darkPrimary
                                    : AppTheme.lightPrimary,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 20),

                  Text(
                    'Overview',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? AppTheme.darkOnSurface
                          : AppTheme.lightOnSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    event.description,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: isDark
                          ? AppTheme.darkOnSurfaceVariant
                          : AppTheme.lightOnSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),

                  if (event.contactEmail.isNotEmpty || event.contactPhone.isNotEmpty) ...[
                  Text(
                    'Contact & Support',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? AppTheme.darkOnSurface
                          : AppTheme.lightOnSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.email_outlined,
                        size: 16,
                        color: isDark
                            ? AppTheme.darkPrimary
                            : AppTheme.lightPrimary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        event.contactEmail,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? AppTheme.darkOnSurface
                              : AppTheme.lightOnSurface,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.phone_outlined,
                        size: 16,
                        color: isDark
                            ? AppTheme.darkPrimary
                            : AppTheme.lightPrimary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        event.contactPhone,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? AppTheme.darkOnSurface
                              : AppTheme.lightOnSurface,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  ],
                  GestureDetector(
                    onTap: () async {
                      final uri = Uri.parse(event.websiteUrl);
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      } else if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Could not open ${event.websiteUrl}'),
                          ),
                        );
                      }
                    },
                    child: Container(
                      width: double.infinity,
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: AppTheme.primaryGradient(isDark),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.aquaGlow.withValues(
                              alpha: isDark ? 0.4 : 0.25,
                            ),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.launch_rounded, color: Colors.white, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Register on Official Page',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailTile(
    bool isDark,
    IconData icon,
    String label,
    String value,
    Color iconColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E2036) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? const Color(0xFF4EF5EC).withValues(alpha: 0.12)
              : const Color(0xFF18D8D0).withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? AppTheme.darkOnSurfaceVariant
                        : AppTheme.lightOnSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: isDark ? AppTheme.darkOnSurface : AppTheme.lightOnSurface,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 2,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.themeMode == ThemeMode.dark;
    final events = _filteredEvents;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Dark clock/battery icons on the light page, light ones on the dark page
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
      backgroundColor: isDark ? AppTheme.darkSurface : AppTheme.lightSurface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (context.canPop()) ...[
                        GestureDetector(
                          onTap: () => context.pop(),
                          child: Container(
                            margin: const EdgeInsets.only(right: 12),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E2036)
                                  : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDark
                                    ? const Color(0xFF4EF5EC).withValues(alpha: 0.2)
                                    : const Color(0xFF18D8D0).withValues(alpha: 0.3),
                              ),
                            ),
                            child: Icon(
                              Icons.arrow_back_rounded,
                              color: isDark
                                  ? AppTheme.darkOnSurface
                                  : AppTheme.lightOnSurface,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Events & Hackathons',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? AppTheme.darkOnSurface
                                  : AppTheme.lightOnSurface,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            width: 60,
                            height: 3,
                            decoration: BoxDecoration(
                              gradient: AppTheme.primaryGradient(isDark),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                    children: ['ALL', 'OPEN', 'CLOSING SOON', 'UPCOMING'].map((status) {
                      final isSelected = _selectedStatus == status;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => _selectedStatus = status),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              gradient: isSelected
                                  ? AppTheme.primaryGradient(isDark)
                                  : null,
                              color: isSelected
                                  ? null
                                  : (isDark
                                        ? const Color(0xFF0E2036)
                                        : Colors.white),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.transparent
                                    : (isDark
                                          ? const Color(0xFF4EF5EC).withValues(alpha: 0.15)
                                          : const Color(0xFF18D8D0).withValues(alpha: 0.2)),
                              ),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: isSelected
                                    ? Colors.white
                                    : (isDark
                                          ? AppTheme.darkOnSurfaceVariant
                                          : AppTheme.lightOnSurfaceVariant),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  ),
                  const SizedBox(height: 12),

                  // Category chips (same style as the state chips)
                  SizedBox(
                    height: 36,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length,
                      itemBuilder: (context, index) {
                        final cat = _categories[index];
                        final isSelected = _selectedCategory == cat;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedCategory = cat),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? (isDark
                                          ? const Color(0xFF18D8D0).withValues(alpha: 0.25)
                                          : AppTheme.lightContainerHighest)
                                    : (isDark
                                          ? const Color(0xFF0E2036).withValues(alpha: 0.5)
                                          : AppTheme.lightContainer),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected
                                      ? (isDark ? const Color(0xFF4EF5EC) : const Color(0xFF18D8D0))
                                      : (isDark ? Colors.transparent : AppTheme.lightOutline.withValues(alpha: 0.4)),
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                cat == 'All' ? 'All types' : (cat == 'Quiz' ? 'Quizzes' : '${cat}s'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  color: isSelected
                                      ? (isDark ? AppTheme.darkPrimary : AppTheme.lightPrimary)
                                      : (isDark ? AppTheme.darkOnSurfaceVariant : AppTheme.lightOnSurfaceVariant),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),

                  SizedBox(
                    height: 36,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _indianStates.length,
                      itemBuilder: (context, index) {
                        final stateName = _indianStates[index];
                        final isSelected = _selectedState == stateName;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedState = stateName),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? (isDark
                                          ? const Color(0xFF18D8D0).withValues(alpha: 0.25)
                                          : AppTheme.lightContainerHighest)
                                    : (isDark
                                          ? const Color(0xFF0E2036).withValues(alpha: 0.5)
                                          : AppTheme.lightContainer),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected
                                      ? (isDark
                                            ? const Color(0xFF4EF5EC)
                                            : const Color(0xFF18D8D0))
                                      : (isDark ? Colors.transparent : AppTheme.lightOutline.withValues(alpha: 0.4)),
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                stateName,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? (isDark
                                            ? AppTheme.darkPrimary
                                            : AppTheme.lightPrimary)
                                      : (isDark
                                            ? AppTheme.darkOnSurfaceVariant
                                            : AppTheme.lightOnSurfaceVariant),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: _loading
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(
                            color: isDark ? AppTheme.darkPrimary : AppTheme.lightPrimary,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Loading live events...\n(first load can take up to a minute)',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? AppTheme.darkOnSurfaceVariant : AppTheme.lightOnSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    )
                  : _error != null && _events.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 44,
                            color: (isDark ? AppTheme.darkPrimary : AppTheme.lightPrimary).withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            "Couldn't load live events",
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppTheme.darkOnSurface : AppTheme.lightOnSurface,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(onPressed: _loadEvents, child: const Text('Try again')),
                        ],
                      ),
                    )
                  : events.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.event_busy_rounded,
                            size: 48,
                            color: isDark
                                ? AppTheme.darkPrimary.withValues(alpha: 0.5)
                                : AppTheme.lightPrimary.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No events found in $_selectedState',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppTheme.darkOnSurface
                                  : AppTheme.lightOnSurface,
                            ),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadEvents,
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        itemCount: events.length,
                        itemBuilder: (context, index) {
                          final event = events[index];
                          return _buildHackathonCard(event, isDark);
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildHackathonCard(HackathonEvent event, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: AppTheme.liquidGlassDecoration(
        isDark: isDark,
        radius: 24,
      ),
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Badge Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: event.status == 'OPEN'
                        ? (isDark ? const Color(0xFF00E676) : AppTheme.oliveGreen).withValues(alpha: 0.15)
                        : const Color(0xFF18D8D0).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: event.status == 'OPEN'
                          ? (isDark ? const Color(0xFF00E676) : AppTheme.oliveGreen)
                          : const Color(0xFF18D8D0),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    event.status,
                    style: TextStyle(
                      color: event.status == 'OPEN'
                          ? (isDark ? const Color(0xFF00E676) : AppTheme.deepOlive)
                          : (isDark
                                ? AppTheme.darkPrimary
                                : AppTheme.lightPrimary),
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.place_rounded,
                        size: 14,
                        color: isDark
                            ? AppTheme.darkOutline
                            : AppTheme.lightOnSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          event.state == 'Remote / Online' ? 'Online' : '${event.state} (${event.mode})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppTheme.darkOutline
                                : AppTheme.lightOnSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Text(
              event.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: isDark
                    ? AppTheme.darkOnSurface
                    : AppTheme.lightOnSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              event.organizer,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: isDark
                    ? AppTheme.darkOnSurfaceVariant
                    : AppTheme.lightOnSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      const FaIcon(
                        FontAwesomeIcons.trophy,
                        size: 14,
                        color: Color(0xFFFFD700),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          event.prizePool,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppTheme.darkOnSurface
                                : AppTheme.lightOnSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_month_rounded,
                      size: 14,
                      color: isDark
                          ? AppTheme.darkPrimary
                          : AppTheme.lightPrimary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      event.cardDate.isNotEmpty ? event.cardDate : event.startDate.split(' - ')[0],
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? AppTheme.darkOnSurfaceVariant
                            : AppTheme.lightOnSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    children: event.tags
                        .take(2)
                        .map(
                          (t) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppTheme.darkContainerHigh
                                  : const Color(0xFFE6F5F3),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              t,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? AppTheme.darkPrimary
                                    : AppTheme.lightPrimary,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                GestureDetector(
                  onTap: () => _showEventDetailModal(event, isDark),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      gradient: AppTheme.primaryGradient(isDark),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.aquaGlow.withValues(
                            alpha: isDark ? 0.35 : 0.2,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Text(
                      'View Details',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
