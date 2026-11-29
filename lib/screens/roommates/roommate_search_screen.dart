import '../../config/backend_config.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/user.dart';
import '../../state/theme_provider.dart';
import '../../config/theme.dart';
import '../../widgets/roommate_card.dart';
import '../../widgets/college_field.dart';
import 'roommate_filter_sheet.dart';

// Soft orange-white gradient palette
const _softOrange = Color(0xFFFF8C38);
const _softOrangeLight = Color(0xFFFFB870);

class RoommateSearchScreen extends StatefulWidget {
  const RoommateSearchScreen({super.key});

  @override
  State<RoommateSearchScreen> createState() => _RoommateSearchScreenState();
}

class _RoommateSearchScreenState extends State<RoommateSearchScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  List<User> _users = [];
  bool _isLoading = true;

  // Filter State
  final _searchController = TextEditingController();
  RoommateFilters _filters = const RoommateFilters();
  // student uid -> state (worked out from their city / area / college)
  Map<String, String> _stateOf = {};

  @override
  void initState() {
    super.initState();
    _fetchUsers();
  }

  Future<void> _fetchUsers() async {
    setState(() => _isLoading = true);
    try {
      final snapshot = await _firestore
          .collection('users')
          .where('isLookingForRoommate', isEqualTo: true)
          .get();

      final users = snapshot.docs
          .map((doc) => User.fromFirestore(doc))
          .toList();

      setState(() {
        _users = users;
        _isLoading = false;
      });
      _loadStates(users);
    } catch (e) {
      setState(() => _isLoading = false);
      debugPrint('Error fetching users: $e');
    }
  }

  List<User> get _filteredUsers {
    return _users.where((user) {
      if (_searchController.text.isNotEmpty) {
        if (!user.name.toLowerCase().contains(
          _searchController.text.toLowerCase(),
        )) {
          return false;
        }
      }
      return _matchesFilters(user, _filters);
    }).toList();
  }

  /// Ask the server which state each student's city / area / college is in.
  Future<void> _loadStates(List<User> users) async {
    try {
      final names = <String>{
        for (final u in users) ...[u.city, u.area, u.college].where((x) => x.trim().isNotEmpty),
      }.take(200).toList();
      if (names.isEmpty) return;
      final uri = Uri.parse('${ClgJoneApiConfig.baseUrl}/api/colleges/state-of')
          .replace(queryParameters: {'names': names.join('|')});
      final res = await http.get(uri).timeout(const Duration(seconds: 60));
      if (res.statusCode != 200) return;
      final map = (jsonDecode(res.body) as Map)['states'] as Map;
      String? pick(User u) => [u.city, u.area, u.college]
          .map((x) => map[x.trim()])
          .firstWhere((s) => s is String && s.isNotEmpty, orElse: () => null) as String?;
      if (!mounted) return;
      setState(() => _stateOf = {
            for (final u in users)
              if (pick(u) != null) u.uid: pick(u)!,
          });
    } catch (_) {
      // state filter falls back to text matching
    }
  }

  bool _matchesFilters(User u, RoommateFilters f) {
    bool has(String hay, String needle) => hay.toLowerCase().contains(needle.toLowerCase());
    if (f.college.isNotEmpty && !collegeMatches(u.college, f.college)) return false;
    if (f.state.isNotEmpty && f.college.isEmpty &&
        _stateOf[u.uid] != f.state && !has('${u.college} ${u.city} ${u.area}', f.state)) {
      return false;
    }
    if (f.city.isNotEmpty && !has('${u.city} ${u.area} ${u.college}', f.city)) return false;
    if (f.budget != 'any') {
      const ranges = {'u6': [0, 6000], '6-10': [6000, 10000], '10-15': [10000, 15000], '15+': [15000, 1e9]};
      final r = ranges[f.budget]!;
      final lo = u.budgetMin, hi = u.budgetMax > 0 ? u.budgetMax : u.budgetMin;
      if (hi <= 0 || hi < r[0] || lo > r[1]) return false; // budget ranges must overlap
    }
    if (f.gender != 'any' && u.gender.toLowerCase() != f.gender) return false;
    if (f.year != 'any') {
      final y = u.year.toLowerCase();
      final ok = f.year == 'pg'
          ? RegExp(r'pg|post|master|m\.?tech|mba|mca|graduate').hasMatch(y)
          : y.contains(f.year) ||
              {'1': 'fresh', '2': 'sophomore', '3': 'junior', '4': 'senior'}[f.year]!.allMatches(y).isNotEmpty;
      if (!ok) return false;
    }
    if (f.sleep != 'any' && u.sleepSchedule.toLowerCase() != f.sleep) return false;
    if (f.nonSmoker && u.smoking.toLowerCase() != 'no') return false;
    if (f.nonDrinker && u.drinking.toLowerCase() != 'no') return false;
    if (f.interests.isNotEmpty && !u.interestTags.any(f.interests.contains)) return false;
    return true;
  }

  void _openFilterSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => RoommateFilterSheet(
        initial: _filters,
        onApply: (f) => setState(() => _filters = f),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.themeMode == ThemeMode.dark;
    final displayUsers = _filteredUsers;

    final primaryColor = isDark ? AppTheme.darkPrimary : AppTheme.lightPrimary;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
      // A see-through page shows black in light theme
      backgroundColor: isDark ? AppTheme.darkSurface : AppTheme.lightSurface,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header ────────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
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
                                  ? AppTheme.darkContainer
                                  : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isDark
                                    ? AppTheme.darkPrimary.withValues(alpha: 0.2)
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
                      // Title with primary accent underline
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Find Roommates',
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
                            width: 50,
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
                  const SizedBox(height: 16),

                  // ── Search Bar + Filter ─────────────────────────────────────
                  Row(
                    children: [
                      // Search bar
                      Expanded(
                        child: Container(
                          decoration: AppTheme.liquidGlassDecoration(
                            isDark: isDark,
                            radius: 20,
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (value) => setState(() {}),
                            style: TextStyle(
                              color: isDark
                                  ? AppTheme.darkOnSurface
                                  : AppTheme.lightOnSurface,
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Search by name...',
                              hintStyle: TextStyle(
                                color: isDark
                                    ? AppTheme.darkOnSurfaceVariant
                                    : AppTheme.lightOnSurfaceVariant,
                              ),
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                color: primaryColor,
                                size: 20,
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Filter button with gradient
                      GestureDetector(
                        onTap: _openFilterSheet,
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: AppTheme.primaryGradient(isDark),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.aquaGlow.withValues(
                                  alpha: isDark ? 0.35 : 0.2,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.tune_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
  
            // ── Grid ──────────────────────────────────────────────────────────
            Expanded(
              child: _isLoading
                  ? Center(
                      child: CircularProgressIndicator(
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          _softOrange,
                        ),
                      ),
                    )
                  : displayUsers.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  _softOrangeLight.withValues(alpha: 0.15),
                                  _softOrange.withValues(alpha: 0.10),
                                ],
                              ),
                            ),
                            child: Icon(
                              Icons.person_search_rounded,
                              size: 48,
                              color: _softOrange.withValues(alpha: 0.60),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No roommates found',
                            style: TextStyle(
                              color: isDark ? Colors.white60 : Colors.black54,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Try adjusting your filters',
                            style: TextStyle(
                              color: isDark ? Colors.white38 : Colors.black38,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.75,
                            crossAxisSpacing: 14,
                            mainAxisSpacing: 14,
                          ),
                      itemCount: displayUsers.length,
                      itemBuilder: (context, index) {
                        final user = displayUsers[index];
                        return RoommateCard(
                          profile: user,
                          matchScore: 85, // Placeholder score
                          isDark: isDark,
                          onTap: () {
                            context.push('/shell/roommate-detail', extra: user);
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}
