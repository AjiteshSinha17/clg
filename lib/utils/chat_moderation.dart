// Public chat moderation - same word list and rules as the website
// (ClgJone client/src/utils/moderation.js), so both apps block the same things.
// Catches tricks like "f*u*c*k", "fuuuck" or "b1tch".

const List<String> _blockedWords = [
  // English
  'fuck', 'fucker', 'fucking', 'motherfucker', 'shit', 'bullshit', 'bitch', 'bastard',
  'asshole', 'dick', 'dickhead', 'cunt', 'pussy', 'slut', 'whore', 'nigger', 'nigga',
  'faggot', 'retard', 'rape', 'rapist', 'porn', 'nude', 'nudes', 'boobs', 'cock', 'wanker',
  'kill yourself', 'kys',
  // Hindi / Hinglish
  'madarchod', 'maderchod', 'mc', 'bhenchod', 'behenchod', 'bhanchod', 'bc', 'chutiya',
  'chutiye', 'chut', 'gaand', 'gand', 'gandu', 'lund', 'lauda', 'lavda', 'loda', 'lodu',
  'randi', 'harami', 'haramkhor', 'kutta', 'kutti', 'kamina', 'kamine', 'bhosdi',
  'bhosdike', 'bhosda', 'jhaat', 'jhatu', 'tatti', 'suar', 'chodu', 'chod',
];

// Short words only match as whole words (so "class" or "mcq" are fine)
const Set<String> _wholeWordOnly = {
  'mc', 'bc', 'chut', 'gand', 'chod', 'dick', 'cock', 'kys', 'suar', 'loda', 'lodu',
  'rape', 'rapist', 'randi', 'tatti', 'lund', 'kutta', 'kutti', 'porn',
};

const Map<String, String> _leet = {
  '0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't', '@': 'a', r'$': 's', '!': 'i',
};

/// Minimum gap between two public chat messages.
const Duration publicChatCooldown = Duration(seconds: 2);

/// How long after sending a message it can still be edited.
const Duration messageEditWindow = Duration(minutes: 2);

const String _blockedReason =
    "Your message has words that aren't allowed in Public chat. Please keep it respectful.";

String _normalize(String text) {
  final lower = text.toLowerCase();
  final buf = StringBuffer();
  for (final ch in lower.split('')) {
    buf.write(_leet[ch] ?? ch);
  }
  // "fuuuuck" -> "fuuck"
  return buf.toString().replaceAllMapped(RegExp(r'(.)\1{2,}'), (m) => '${m[1]}${m[1]}');
}

String _collapse(String s) => s.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
String _squash(String s) => _collapse(s.replaceAll(RegExp(r'[^a-z]'), ''));

/// Returns null if the message is fine, or the reason it was blocked.
String? checkPublicMessage(String text) {
  final raw = text;
  if (raw.trim().isEmpty) return null;
  if (raw.length > 1000) return 'Message is too long (max 1000 characters).';

  final norm = _normalize(raw);
  final words = norm.split(RegExp(r'[^a-z]+')).where((w) => w.isNotEmpty).toList();
  final wordSet = words.map(_collapse).toSet();
  final squashedAll = _squash(norm);

  // "f*u*c*k" / "f u c k" -> single letters joined back together
  final spelledOut = <String>[];
  var run = '';
  for (final w in words) {
    if (w.length == 1) {
      run += w;
    } else {
      if (run.length > 1) spelledOut.add(run);
      run = '';
    }
  }
  if (run.length > 1) spelledOut.add(run);
  words.addAll(spelledOut);
  wordSet.addAll(spelledOut.map(_collapse));

  final spaced = norm.replaceAll(RegExp(r'[^a-z ]+'), ' ').replaceAll(RegExp(r'\s+'), ' ');

  for (final bad in _blockedWords) {
    final badSquashed = _squash(bad);
    if (bad.contains(' ')) {
      if (spaced.contains(bad)) return _blockedReason;
      continue;
    }
    if (_wholeWordOnly.contains(bad)) {
      if (wordSet.contains(badSquashed)) return _blockedReason;
      continue;
    }
    if (words.any((w) => _squash(w).contains(badSquashed))) return _blockedReason;
    if (badSquashed.length >= 5 && squashedAll.contains(badSquashed)) return _blockedReason;
  }
  return null;
}
