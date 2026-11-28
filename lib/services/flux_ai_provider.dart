import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../config/backend_config.dart';
import '../models/flux_chat_message.dart';
import 'flux_ai_state.dart';

// Flux AI runs on the ClgJone server (Google Gemini + tools for hostels,
// AKTU notes, roadmaps, docs and live events). No AI key is stored in the app.

// Questions that need the student's location (only then do we ask for it)
final RegExp _needsLocation = RegExp(
  r'\b(near me|nearby|around me|close to me|my location)\b',
  caseSensitive: false,
);

class _LocationProblem implements Exception {
  final String message;
  const _LocationProblem(this.message);
}

class FluxAiProvider extends ChangeNotifier {
  FluxAiState _state = const FluxAiState();

  FluxAiState get state => _state;

  void _setState(FluxAiState newState) {
    _state = newState;
    notifyListeners();
  }

  void addWelcomeMessage() {
    if (_state.messages.isNotEmpty) return;

    final nextMessages = [
      ..._state.messages,
      FluxChatMessage.ai(
        'Hello there! 👋 I am **Flux**, your ClgJone academic assistant.\n\n'
        'I can find **hostels & PGs near you**, **AKTU notes** by subject code, **roadmaps**, **official docs** and **live college events** - or help with studies and ClgJone.\n\n'
        "_Powered by Google Gemini (free tier) - please don't share passwords or private details._",
        isMarkdown: true,
      ),
    ];
    _setState(_state.copyWith(messages: nextMessages));
  }

  Future<void> sendMessage(String message) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty || _state.isLoading) return;

    _setState(
      _state.copyWith(
        messages: [..._state.messages, FluxChatMessage.user(trimmed)],
        isLoading: true,
        autoScroll: true,
      ),
    );

    try {
      final reply = await _getAiResponse(trimmed);
      _setState(
        _state.copyWith(
          messages: [
            ..._state.messages,
            FluxChatMessage.ai(reply, isMarkdown: true),
          ],
        ),
      );
    } catch (e) {
      if (kDebugMode) {
        print('Flux AI error: $e');
      }
      _setState(
        _state.copyWith(
          messages: [
            ..._state.messages,
            FluxChatMessage.ai(
              '⚠️ Sorry, I encountered an error processing your request. '
              'Please try again or check your connection.',
            ),
          ],
        ),
      );
    } finally {
      _setState(_state.copyWith(isLoading: false));
    }
  }

  static const String _tellMeYourArea =
      'You can also just tell me your area or college, like **"hostels near Knowledge Park III"**.';

  /// Current location, only if the student allows it.
  /// Throws a [_LocationProblem] with a message for the student otherwise.
  Future<Map<String, double>> _getLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const _LocationProblem(
        "📍 Your phone's **location is off**. Turn it on and ask me again.\n\n$_tellMeYourArea",
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const _LocationProblem(
        "📍 ClgJone isn't allowed to use your location. You can allow it in "
        '**Settings > Apps > ClgJone > Permissions > Location**.\n\n$_tellMeYourArea',
      );
    }
    if (permission == LocationPermission.denied) {
      throw const _LocationProblem("📍 No problem, I won't use your location. $_tellMeYourArea");
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return {'lat': pos.latitude, 'lon': pos.longitude};
    } catch (_) {
      throw const _LocationProblem("📍 I couldn't get your location right now.\n\n$_tellMeYourArea");
    }
  }

  /// Flux couldn't be reached. Say so clearly; add a saved answer only when one fits.
  String _offlineReply(String message, [String? reason]) {
    final notice = '⚠️ **${reason ?? "Flux couldn't answer right now. Check your internet and try again."}**';
    final saved = _getFallbackResponse(message);
    if (saved.startsWith('Thanks for your question')) return notice;
    return '$notice\n\n_Until then, here is a saved answer (not from the AI):_\n\n$saved';
  }

  Future<String> _getAiResponse(String message) async {
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) return _offlineReply(message, 'Please log in again to use Flux.');

      final location = _needsLocation.hasMatch(message) ? await _getLocation() : null;

      // Conversation so far (from the first question, skipping the greeting)
      final history = _state.messages
          .skipWhile((m) => m.type != FluxMessageType.user)
          .where((m) => m.content.trim().isNotEmpty)
          .map((m) => {
                'role': m.type == FluxMessageType.user ? 'user' : 'model',
                'text': m.content,
              })
          .toList();

      final response = await http
          .post(
            Uri.parse('${ClgJoneApiConfig.baseUrl}/api/ai/chat'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'messages': history,
              if (location != null) 'location': location,
            }),
          )
          // The free server can take ~50s to wake up
          .timeout(const Duration(seconds: 90));

      final data = jsonDecode(response.body);
      if (response.statusCode == 200 && data is Map && data['reply'] is String) {
        return data['reply'] as String;
      }
      if (response.statusCode == 429 && data is Map && data['message'] is String) {
        return '⏳ ${data['message']}';
      }
      final serverMessage = data is Map && data['message'] is String ? data['message'] as String : null;
      return _offlineReply(message, response.statusCode == 503 ? serverMessage : null);
    } on _LocationProblem catch (problem) {
      return problem.message;
    } catch (e) {
      if (kDebugMode) print('Flux AI request failed: $e');
      return _offlineReply(message);
    }
  }

  String _getFallbackResponse(String message) {
    final lower = message.toLowerCase();

    // --- AKTU Notes Finder -------------------------------------------------
    final hasAktu = lower.contains('aktu');
    final hasNotes = lower.contains('notes');
    final subjectCodeMatch =
        RegExp(r'\b[a-z]{2}\s?\d{3}\b', caseSensitive: false)
            .firstMatch(lower);

    if (hasAktu || hasNotes || subjectCodeMatch != null) {
      String subject = 'AKTU B.Tech Subject';
      String semester = 'Not specified';
      String notesUrl = 'https://notesgallery.com/b-tech-aktu/';

      // Try to infer year / semester from text
      if (lower.contains('1st') || lower.contains('first year')) {
        semester = '1st Year';
        notesUrl = 'https://notesgallery.com/b-tech-aktu/1st-year';
      } else if (lower.contains('2nd') || lower.contains('second year')) {
        semester = '2nd Year';
        notesUrl = 'https://notesgallery.com/b-tech-aktu/2nd-year';
      } else if (lower.contains('3rd') || lower.contains('third year')) {
        semester = '3rd Year';
        notesUrl = 'https://notesgallery.com/b-tech-aktu/3rd-year';
      } else if (lower.contains('4th') || lower.contains('fourth year')) {
        semester = '4th Year';
        notesUrl = 'https://notesgallery.com/b-tech-aktu/4th-year';
      }

      if (subjectCodeMatch != null) {
        subject = subjectCodeMatch.group(0)!.toUpperCase();
      }

      return '''📚 Subject: $subject
🎓 Semester: $semester

Download Notes:
$notesUrl

Source: [Note Gallery](https://notesgallery.com/b-tech-aktu/)  
_(If this link doesn't match your exact subject, search by code or subject name on Note Gallery.)_''';
    }

    // --- Roadmap.sh style learning paths ----------------------------------
    if (lower.contains('flutter')) {
      return '''🚀 Learning Path: Flutter Development

1️⃣ Roadmap  
https://roadmap.sh/flutter

2️⃣ Official Documentation  
https://docs.flutter.dev

3️⃣ GitHub Learning Resources  
- https://github.com/flutter/flutter  
- https://github.com/Solido/awesome-flutter  

4️⃣ Beginner Guide  
- Learn Dart basics  
- Build simple UIs and navigation  
- Learn state management  
- Connect APIs / Firebase  
- Publish 1–2 real apps.''';
    }

    if (lower.contains('frontend') ||
        lower.contains('front-end') ||
        lower.contains('front end') ||
        lower.contains('web dev') ||
        lower.contains('web development')) {
      return '''🚀 Learning Path: Frontend Development

1️⃣ Roadmap  
https://roadmap.sh/frontend

2️⃣ Official Documentation  
- HTML/CSS: https://developer.mozilla.org/en-US/docs/Web  
- React: https://react.dev  

3️⃣ GitHub Learning Resources  
- https://github.com/kamranahmedse/developer-roadmap  
- https://github.com/enaqx/awesome-react  

4️⃣ Beginner Guide  
- Learn HTML & CSS + responsive design  
- Learn modern JavaScript (ES6+, DOM, async/await)  
- Pick a framework (React/Next.js, Vue, or Angular) and build 3–4 projects  
- Learn APIs, auth, and state management  
- Deploy with Vercel/Netlify and iterate.''';
    }

    if (lower.contains('backend')) {
      return '''🚀 Learning Path: Backend Development

1️⃣ Roadmap  
https://roadmap.sh/backend

2️⃣ Official Documentation  
- https://nodejs.org/en/docs  
- https://expressjs.com/  

3️⃣ GitHub Learning Resources  
- https://github.com/kamranahmedse/developer-roadmap  
- https://github.com/donnemartin/system-design-primer  

4️⃣ Beginner Guide  
- Pick one language (JS/TS, Python, or Java)  
- Learn HTTP + REST APIs and JSON  
- Build CRUD APIs with a DB (PostgreSQL/MongoDB)  
- Add authentication and validation  
- Learn deployment (Render/Railway) and basic system design.''';
    }

    if (lower.contains('devops')) {
      return '''🚀 Learning Path: DevOps Engineering

1️⃣ Roadmap  
https://roadmap.sh/devops

2️⃣ Official Documentation  
- Docker: https://docs.docker.com/  
- Kubernetes: https://kubernetes.io/docs/  

3️⃣ GitHub Learning Resources  
- https://github.com/kamranahmedse/developer-roadmap  

4️⃣ Beginner Guide  
- Learn Linux & shell basics  
- Learn Git, CI/CD, and Docker  
- Practice deploying apps to a cloud provider  
- Add Kubernetes, monitoring, and IaC (Terraform/Ansible).''';
    }

    if (lower.contains('cybersecurity') || lower.contains('cyber security')) {
      return '''🚀 Learning Path: Cybersecurity

1️⃣ Roadmap  
https://roadmap.sh/cyber-security

2️⃣ Official Documentation / Resources  
- https://owasp.org/  
- https://www.sans.org/  

3️⃣ GitHub Learning Resources  
- https://github.com/kamranahmedse/developer-roadmap  

4️⃣ Beginner Guide  
- Learn networking and Linux basics  
- Study OWASP Top 10 and web security  
- Practice with CTF platforms (Hack The Box, TryHackMe)  
- Learn tools (Burp, Nmap, Metasploit) and report writing.''';
    }

    if (lower.contains('data science') ||
        lower.contains('data scientist') ||
        lower.contains('ai engineer') ||
        lower.contains('machine learning')) {
      return '''🚀 Learning Path: Data Science / AI

1️⃣ Roadmap  
https://roadmap.sh/ai-data-scientist

2️⃣ Official Documentation / Resources  
- Python: https://docs.python.org/3/  
- scikit-learn: https://scikit-learn.org/  

3️⃣ GitHub Learning Resources  
- https://github.com/kamranahmedse/developer-roadmap  

4️⃣ Beginner Guide  
- Learn Python and statistics basics  
- Learn NumPy, Pandas, Matplotlib/Seaborn  
- Practice ML with scikit-learn on real datasets  
- Build and document 3–4 small ML projects.''';
    }

    // Generic academic helper
    return '''Thanks for your question! 🤔

I'm Flux, your academic assistant in ClgJone.

I can help you with:
- **AKTU notes & documentation links**  
- **Learning roadmaps** (Flutter, Backend, Frontend, DevOps, AI, Cybersecurity)  
- **Career guidance & study resources**  

Examples you can try:
- "AKTU 1st year notes"
- "CS301 AKTU notes"
- "Flutter roadmap"
- "Backend development roadmap"
- "DevOps learning path"''';
  }
}

