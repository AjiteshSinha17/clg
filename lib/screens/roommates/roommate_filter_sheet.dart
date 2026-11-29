import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/theme.dart';
import '../../state/theme_provider.dart';
import '../../widgets/college_field.dart';

/// Roommate filters. Same options as the website.
class RoommateFilters {
  final String college;
  final String state;
  final String city;
  final String budget; // any | u6 | 6-10 | 10-15 | 15+
  final String gender; // any | male | female
  final String year; // any | 1 | 2 | 3 | 4 | pg
  final String sleep; // any | early | late | flexible
  final bool nonSmoker;
  final bool nonDrinker;
  final List<String> interests;

  const RoommateFilters({
    this.college = '',
    this.state = '',
    this.city = '',
    this.budget = 'any',
    this.gender = 'any',
    this.year = 'any',
    this.sleep = 'any',
    this.nonSmoker = false,
    this.nonDrinker = false,
    this.interests = const [],
  });

  int get activeCount => [
        college.isNotEmpty,
        state.isNotEmpty,
        city.isNotEmpty,
        budget != 'any',
        gender != 'any',
        year != 'any',
        sleep != 'any',
        nonSmoker,
        nonDrinker,
        interests.isNotEmpty,
      ].where((x) => x).length;
}

const indianStates = [
  'Andaman and Nicobar Islands', 'Andhra Pradesh', 'Arunachal Pradesh', 'Assam', 'Bihar', 'Chandigarh',
  'Chhattisgarh', 'Dadra and Nagar Haveli and Daman and Diu', 'Delhi', 'Goa', 'Gujarat', 'Haryana',
  'Himachal Pradesh', 'Jammu and Kashmir', 'Jharkhand', 'Karnataka', 'Kerala', 'Ladakh', 'Lakshadweep',
  'Madhya Pradesh', 'Maharashtra', 'Manipur', 'Meghalaya', 'Mizoram', 'Nagaland', 'Odisha', 'Puducherry',
  'Punjab', 'Rajasthan', 'Sikkim', 'Tamil Nadu', 'Telangana', 'Tripura', 'Uttar Pradesh', 'Uttarakhand',
  'West Bengal',
];

class RoommateFilterSheet extends StatefulWidget {
  final RoommateFilters initial;
  final ValueChanged<RoommateFilters> onApply;

  const RoommateFilterSheet({super.key, required this.initial, required this.onApply});

  @override
  State<RoommateFilterSheet> createState() => _RoommateFilterSheetState();
}

class _RoommateFilterSheetState extends State<RoommateFilterSheet> {
  late final TextEditingController _college = TextEditingController(text: widget.initial.college);
  late final TextEditingController _city = TextEditingController(text: widget.initial.city);
  late String _state = widget.initial.state;
  late String _budget = widget.initial.budget;
  late String _gender = widget.initial.gender;
  late String _year = widget.initial.year;
  late String _sleep = widget.initial.sleep;
  late bool _nonSmoker = widget.initial.nonSmoker;
  late bool _nonDrinker = widget.initial.nonDrinker;
  late final List<String> _interests = [...widget.initial.interests];

  static const _interestOptions = [
    'Travel', 'Gaming', 'Music', 'Coding', 'Fitness', 'Reading', 'Movies', 'Sports', 'Cooking', 'Art', 'Photography',
  ];

  @override
  void dispose() {
    _college.dispose();
    _city.dispose();
    super.dispose();
  }

  RoommateFilters get _current => RoommateFilters(
        college: _college.text.trim(),
        state: _state,
        city: _city.text.trim(),
        budget: _budget,
        gender: _gender,
        year: _year,
        sleep: _sleep,
        nonSmoker: _nonSmoker,
        nonDrinker: _nonDrinker,
        interests: [..._interests],
      );

  void _clear() => setState(() {
        _college.clear();
        _city.clear();
        _state = '';
        _budget = _gender = _year = _sleep = 'any';
        _nonSmoker = _nonDrinker = false;
        _interests.clear();
      });

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).themeMode == ThemeMode.dark;
    final onSurface = isDark ? AppTheme.darkOnSurface : AppTheme.lightOnSurface;
    final primary = isDark ? AppTheme.darkPrimary : AppTheme.lightPrimary;
    final fill = isDark ? AppTheme.darkContainerHigh : AppTheme.lightContainerHigh;

    InputDecoration box(String hint, IconData icon) => InputDecoration(
          hintText: hint,
          prefixIcon: Icon(icon, color: primary, size: 20),
          filled: true,
          fillColor: fill,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        );

    Widget section(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title.toUpperCase(),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.1, color: primary)),
            const SizedBox(height: 8),
            child,
          ]),
        );

    Widget chips(Map<String, String> options, String value, ValueChanged<String> onPick) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in options.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: value == e.key,
                onSelected: (_) => setState(() => onPick(e.key)),
                selectedColor: primary.withValues(alpha: isDark ? 0.3 : 0.15),
                labelStyle: TextStyle(color: onSurface, fontWeight: value == e.key ? FontWeight.bold : FontWeight.w500),
                side: BorderSide(color: value == e.key ? primary : (isDark ? AppTheme.darkOutlineVariant : AppTheme.lightOutline).withValues(alpha: 0.5)),
                backgroundColor: isDark ? AppTheme.darkContainer : AppTheme.lightContainer,
                showCheckmark: false,
              ),
          ],
        );

    final count = _current.activeCount;

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkSurface : AppTheme.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: isDark ? AppTheme.glassBorderDark : AppTheme.glassBorderLight,
      ),
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
            child: Row(children: [
              Expanded(
                child: Text('Filter Roommates',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: onSurface)),
              ),
              IconButton(icon: Icon(Icons.close_rounded, color: onSurface), onPressed: () => Navigator.pop(context)),
            ]),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              children: [
                section('State', DropdownButtonFormField<String>(
                  initialValue: _state.isEmpty ? null : _state,
                  isExpanded: true,
                  decoration: box('Any state', Icons.map_rounded),
                  dropdownColor: isDark ? AppTheme.darkContainer : AppTheme.lightContainer,
                  style: TextStyle(color: onSurface, fontSize: 14),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Any state')),
                    for (final s in indianStates) DropdownMenuItem(value: s, child: Text(s)),
                  ],
                  onChanged: (v) => setState(() => _state = v ?? ''),
                )),
                section('College', CollegeField(
                  controller: _college,
                  state: _state,
                  style: TextStyle(color: onSurface),
                  decoration: box('Search any Indian college', Icons.school_rounded),
                  onSelected: (c) => setState(() => _state = _state.isEmpty ? c.state : _state),
                )),
                section('City or area', TextField(
                  controller: _city,
                  style: TextStyle(color: onSurface),
                  onChanged: (_) => setState(() {}),
                  decoration: box('e.g. Knowledge Park, Noida', Icons.location_on_rounded),
                )),
                section('Budget per month', chips(
                  {'any': 'Any', 'u6': 'Under ₹6k', '6-10': '₹6k-10k', '10-15': '₹10k-15k', '15+': '₹15k+'},
                  _budget, (v) => _budget = v)),
                section('Gender', chips({'any': 'Any', 'male': 'Male', 'female': 'Female'}, _gender, (v) => _gender = v)),
                section('Year', chips(
                  {'any': 'Any', '1': '1st', '2': '2nd', '3': '3rd', '4': '4th', 'pg': 'PG'}, _year, (v) => _year = v)),
                section('Sleep', chips(
                  {'any': 'Any', 'early': 'Early bird', 'late': 'Night owl', 'flexible': 'Flexible'}, _sleep, (v) => _sleep = v)),
                section('Lifestyle', Column(children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Non-smokers only', style: TextStyle(color: onSurface)),
                    value: _nonSmoker,
                    activeTrackColor: primary,
                    onChanged: (v) => setState(() => _nonSmoker = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Non-drinkers only', style: TextStyle(color: onSurface)),
                    value: _nonDrinker,
                    activeTrackColor: primary,
                    onChanged: (v) => setState(() => _nonDrinker = v),
                  ),
                ])),
                section('Interests', Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final i in _interestOptions)
                    FilterChip(
                      label: Text(i),
                      selected: _interests.contains(i),
                      onSelected: (on) => setState(() => on ? _interests.add(i) : _interests.remove(i)),
                      selectedColor: primary.withValues(alpha: isDark ? 0.3 : 0.15),
                      checkmarkColor: primary,
                      labelStyle: TextStyle(color: onSurface),
                      backgroundColor: isDark ? AppTheme.darkContainer : AppTheme.lightContainer,
                    ),
                ])),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: count == 0 ? null : _clear,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    foregroundColor: primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Clear all'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: () {
                    widget.onApply(_current);
                    Navigator.pop(context);
                  },
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    backgroundColor: isDark ? AppTheme.darkPrimaryContainer : AppTheme.lightPrimary,
                    foregroundColor: isDark ? AppTheme.darkOnPrimary : Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text(count == 0 ? 'Apply filters' : 'Apply $count filter${count == 1 ? '' : 's'}'),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
