import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/backend_config.dart';
import '../config/theme.dart';

/// A college from the official AISHE directory (via the ClgJone server).
class CollegeOption {
  final String id;
  final String name;
  final String district;
  final String state;
  final String type;

  const CollegeOption({
    required this.id,
    required this.name,
    required this.district,
    required this.state,
    required this.type,
  });

  factory CollegeOption.fromJson(Map<String, dynamic> j) => CollegeOption(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? ''}',
        district: '${j['district'] ?? ''}',
        state: '${j['state'] ?? ''}',
        type: '${j['type'] ?? ''}',
      );
}

Future<List<CollegeOption>> searchColleges(String q, {String? state}) async {
  final uri = Uri.parse('${ClgJoneApiConfig.baseUrl}/api/colleges').replace(queryParameters: {
    'q': q,
    'limit': '8',
    if (state != null && state.isNotEmpty) 'state': state,
  });
  final res = await http.get(uri).timeout(const Duration(seconds: 60));
  if (res.statusCode != 200) return [];
  final list = (jsonDecode(res.body) as Map)['results'];
  return list is List ? list.whereType<Map>().map((m) => CollegeOption.fromJson(Map<String, dynamic>.from(m))).toList() : [];
}

/// True when a student's typed college matches the chosen official college
/// (handles "Amity" vs "Amity University, Uttar Pradesh", "GNIT", etc.).
bool collegeMatches(String studentCollege, String chosen) {
  String norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  String initials(String s) => norm(s.split(',').first)
      .split(' ')
      .where((w) => w.isNotEmpty && !{'of', 'and', 'the', 'for', 'in'}.contains(w))
      .map((w) => w[0])
      .join();
  final a = norm(studentCollege);
  final b = norm(chosen);
  if (a.isEmpty || b.isEmpty) return false;
  final bMain = norm(chosen.split(',').first);
  return a == b || a.contains(bMain) || bMain.contains(a) || a.replaceAll(' ', '') == initials(chosen);
}

/// Text box with live suggestions from the official college list.
/// Students can still type a college that isn't listed.
class CollegeField extends StatefulWidget {
  final TextEditingController controller;
  final InputDecoration decoration;
  final String? state;
  final ValueChanged<CollegeOption>? onSelected;
  final FormFieldValidator<String>? validator;
  final TextStyle? style;

  const CollegeField({
    super.key,
    required this.controller,
    required this.decoration,
    this.state,
    this.onSelected,
    this.validator,
    this.style,
  });

  @override
  State<CollegeField> createState() => _CollegeFieldState();
}

class _CollegeFieldState extends State<CollegeField> {
  Timer? _debounce;
  List<CollegeOption> _options = [];
  bool _loading = false;
  String _lastPicked = '';

  void _onChanged(String text) {
    _debounce?.cancel();
    if (text.trim().length < 2 || text == _lastPicked) {
      setState(() => _options = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      setState(() => _loading = true);
      try {
        final found = await searchColleges(text.trim(), state: widget.state);
        if (mounted && widget.controller.text == text) setState(() => _options = found);
      } catch (_) {
        if (mounted) setState(() => _options = []);
      } finally {
        if (mounted) setState(() => _loading = false);
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppTheme.darkPrimary : AppTheme.lightPrimary;
    final sub = isDark ? AppTheme.darkOnSurfaceVariant : AppTheme.lightOnSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: widget.controller,
          style: widget.style,
          validator: widget.validator,
          onChanged: _onChanged,
          decoration: widget.decoration.copyWith(
            suffixIcon: _loading
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : widget.decoration.suffixIcon,
          ),
        ),
        if (_options.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 6),
            decoration: AppTheme.liquidGlassDecoration(isDark: isDark, radius: 14)
                .copyWith(color: isDark ? AppTheme.darkContainer : AppTheme.lightContainer),
            child: Column(
              children: [
                for (final o in _options)
                  ListTile(
                    dense: true,
                    leading: Icon(o.type == 'University' ? Icons.account_balance_rounded : Icons.school_rounded,
                        color: primary, size: 20),
                    title: Text(o.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontWeight: FontWeight.w600, color: isDark ? AppTheme.darkOnSurface : AppTheme.lightOnSurface)),
                    subtitle: Text('${o.district}, ${o.state}', style: TextStyle(color: sub, fontSize: 12)),
                    onTap: () {
                      _lastPicked = o.name;
                      widget.controller.text = o.name;
                      setState(() => _options = []);
                      FocusScope.of(context).unfocus();
                      widget.onSelected?.call(o);
                    },
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Text('Official AISHE list (Ministry of Education)',
                      style: TextStyle(fontSize: 10, color: sub)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
