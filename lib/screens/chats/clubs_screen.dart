import 'package:flutter/material.dart';

import '../../config/theme.dart';
import '../../services/clubs_service.dart';
import 'community_chat_screen.dart';

/// Clubs (same as the website's Communities): request to join, the creator
/// approves, members chat in the club room.
class ClubsScreen extends StatefulWidget {
  const ClubsScreen({super.key});

  @override
  State<ClubsScreen> createState() => _ClubsScreenState();
}

class _ClubsScreenState extends State<ClubsScreen> {
  final ClubsService _service = ClubsService();
  List<Club> _clubs = [];
  bool _loading = true;
  String? _error;
  final Set<String> _busy = {};

  static const _categories = [
    'General',
    'Coding & Tech',
    'Sports & Fitness',
    'Music & Performing Arts',
    'Gaming & Esports',
    'Photography & Design',
    'Entrepreneurship & Startups',
    'College Clubs',
    'Events & Meetups',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _clubs.isEmpty;
      _error = null;
    });
    try {
      final clubs = await _service.getClubs();
      if (!mounted) return;
      setState(() {
        _clubs = clubs;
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

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(String key, Future<String> Function() action) async {
    if (_busy.contains(key)) return;
    setState(() => _busy.add(key));
    try {
      _snack(await action());
      await _load();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy.remove(key));
    }
  }

  void _openChat(Club club) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CommunityChatScreen(
          roomId: club.roomKey,
          moderated: false,
          title: club.name,
        ),
      ),
    );
  }

  Future<void> _showCreateClub() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var category = _categories.first;
    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: const Text('New club'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Club name'),
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'What is it about?'),
                  minLines: 1,
                  maxLines: 3,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    for (final c in _categories) DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setDialog(() => category = v ?? category),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameCtrl.text.trim().length < 2) return;
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (created != true) return;
    await _run('create', () => _service.createClub(
          name: nameCtrl.text.trim(),
          description: descCtrl.text.trim(),
          category: category,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;
    final primary = isDark ? AppTheme.darkPrimary : AppTheme.lightPrimary;
    final onSurface = isDark ? AppTheme.darkOnSurface : AppTheme.lightOnSurface;
    final onVariant = isDark ? AppTheme.darkOnSurfaceVariant : AppTheme.lightOnSurfaceVariant;

    Widget body;
    if (_loading) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: colorScheme.primary),
            const SizedBox(height: 14),
            Text('Loading clubs... (first load can take up to a minute)',
                textAlign: TextAlign.center, style: TextStyle(color: onVariant, fontSize: 13)),
          ],
        ),
      );
    } else if (_error != null && _clubs.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 44, color: primary.withValues(alpha: 0.6)),
              const SizedBox(height: 10),
              Text("Couldn't load clubs", style: TextStyle(color: onSurface, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: onVariant, fontSize: 12)),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _load, child: const Text('Try again')),
            ],
          ),
        ),
      );
    } else if (_clubs.isEmpty) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.groups_rounded, size: 48, color: primary.withValues(alpha: 0.6)),
            const SizedBox(height: 10),
            Text('No clubs yet - start the first one!', style: TextStyle(color: onVariant)),
          ],
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
          itemCount: _clubs.length,
          itemBuilder: (context, i) => _ClubCard(
            club: _clubs[i],
            isDark: isDark,
            busy: _busy,
            onOpenChat: () => _openChat(_clubs[i]),
            onJoinToggle: () {
              final c = _clubs[i];
              _run(c.id, () => (c.isMember || c.hasRequested)
                  ? _service.leaveOrCancel(c.id)
                  : _service.requestToJoin(c.id));
            },
            onApprove: (r) => _run('${_clubs[i].id}:${r.uid}', () => _service.approve(_clubs[i].id, r.uid)),
            onReject: (r) => _run('${_clubs[i].id}:${r.uid}', () => _service.reject(_clubs[i].id, r.uid)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: body,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-club',
        onPressed: _busy.contains('create') ? null : _showCreateClub,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New club'),
      ),
    );
  }
}

class _ClubCard extends StatelessWidget {
  final Club club;
  final bool isDark;
  final Set<String> busy;
  final VoidCallback onOpenChat;
  final VoidCallback onJoinToggle;
  final void Function(ClubRequester) onApprove;
  final void Function(ClubRequester) onReject;

  const _ClubCard({
    required this.club,
    required this.isDark,
    required this.busy,
    required this.onOpenChat,
    required this.onJoinToggle,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final primary = isDark ? AppTheme.darkPrimary : AppTheme.lightPrimary;
    final onSurface = isDark ? AppTheme.darkOnSurface : AppTheme.lightOnSurface;
    final onVariant = isDark ? AppTheme.darkOnSurfaceVariant : AppTheme.lightOnSurfaceVariant;
    final joinBusy = busy.contains(club.id);

    final String joinLabel = club.isCreator
        ? 'Your club'
        : club.isMember
            ? 'Joined'
            : club.hasRequested
                ? 'Requested'
                : 'Request to join';
    final IconData joinIcon = club.isCreator || club.isMember
        ? Icons.check_rounded
        : club.hasRequested
            ? Icons.schedule_rounded
            : Icons.add_rounded;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: GestureDetector(
        onTap: club.canChat ? onOpenChat : null,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.liquidGlassDecoration(isDark: isDark, radius: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isDark ? AppTheme.darkContainer : Colors.white,
                      border: Border.all(color: primary, width: 1.5),
                    ),
                    child: Icon(Icons.groups_rounded, color: primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          club.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: onSurface),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            if (!club.canChat) ...[
                              Icon(Icons.lock_rounded, size: 12, color: onVariant),
                              const SizedBox(width: 3),
                            ],
                            Flexible(
                              child: Text(
                                '${club.memberCount} members • ${club.category}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: onVariant),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (club.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  club.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: onVariant),
                ),
              ],
              // Join requests - only the creator sees these
              if (club.isCreator && club.pendingRequests.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${club.pendingRequests.length} join request${club.pendingRequests.length > 1 ? 's' : ''}',
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: onSurface),
                      ),
                      for (final r in club.pendingRequests)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 13,
                                backgroundColor: isDark ? AppTheme.darkContainer : Colors.white,
                                backgroundImage: r.avatarUrl.isNotEmpty ? NetworkImage(r.avatarUrl) : null,
                                child: r.avatarUrl.isEmpty
                                    ? Text(r.name.isNotEmpty ? r.name[0].toUpperCase() : '?',
                                        style: TextStyle(fontSize: 11, color: onSurface))
                                    : null,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(r.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 13, color: onSurface)),
                              ),
                              if (busy.contains('${club.id}:${r.uid}'))
                                const SizedBox(
                                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                              else ...[
                                TextButton(onPressed: () => onReject(r), child: const Text('Reject')),
                                FilledButton(
                                  onPressed: () => onApprove(r),
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                  ),
                                  child: const Text('Approve'),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: club.isMember || club.isCreator || club.hasRequested
                        ? OutlinedButton.icon(
                            onPressed: club.isCreator || joinBusy ? null : onJoinToggle,
                            icon: joinBusy
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                : Icon(joinIcon, size: 18),
                            label: Text(joinLabel),
                          )
                        : FilledButton.icon(
                            onPressed: joinBusy ? null : onJoinToggle,
                            icon: joinBusy
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                : Icon(joinIcon, size: 18),
                            label: Text(joinLabel),
                          ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: club.canChat ? onOpenChat : null,
                    tooltip: club.canChat ? 'Open club chat' : 'Join to chat',
                    icon: const Icon(Icons.chat_bubble_outline_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
