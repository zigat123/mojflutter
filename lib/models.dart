import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class Subreddit {
  final String name;
  final String description;
  Subreddit({required this.name, required this.description});

  Map<String, dynamic> toMap() => {'name': name, 'description': description};

  factory Subreddit.fromMap(Map m) => Subreddit(name: m['name'] as String, description: m['description'] as String);
}

class Comment {
  final String id;
  final String body;
  Comment({required this.id, required this.body});

  Map<String, dynamic> toMap() => {'id': id, 'body': body};

  factory Comment.fromMap(Map m) => Comment(id: m['id'] as String, body: m['body'] as String);
}

class Post {
  final String id;
  final String subreddit;
  final String title;
  final String body;
  final String author;
  int votes;
  final List<Comment> comments;
  Post({required this.id, required this.subreddit, required this.author, required this.title, required this.body, this.votes = 0, List<Comment>? comments}) : comments = comments ?? [];

  Map<String, dynamic> toMap() => {
        'id': id,
        'subreddit': subreddit,
        'author': author,
        'title': title,
        'body': body,
        'votes': votes,
        'comments': comments.map((c) => c.toMap()).toList(),
      };

  factory Post.fromMap(Map m) => Post(
        id: m['id'] as String,
        subreddit: m['subreddit'] as String,
        author: m['author'] as String,
        title: m['title'] as String,
        body: m['body'] as String,
        votes: (m['votes'] as num?)?.toInt() ?? 0,
        comments: ((m['comments'] as List<dynamic>?) ?? []).map((e) => Comment.fromMap(Map.from(e as Map))).toList(),
      );
}

class InMemoryRepository {
  InMemoryRepository._internal();

  static final InMemoryRepository instance = InMemoryRepository._internal();

  final List<Subreddit> subreddits = [];
  final List<Post> posts = [];
  String? currentUser;
  final Map<String, UserProfile> _profiles = {};

  static String _nextId() => DateTime.now().microsecondsSinceEpoch.toString();

  Map<String, dynamic> toMap() {
    return {
      'subreddits': subreddits.map((s) => s.toMap()).toList(),
      'posts': posts.map((p) => p.toMap()).toList(),
      'currentUser': currentUser,
      'profiles': _profiles.map((k, v) => MapEntry(k, v.toMap())),
    };
  }

  void fromMap(Map m) {
    subreddits.clear();
    posts.clear();
    final sList = (m['subreddits'] as List<dynamic>?) ?? [];
    for (var s in sList) {
      subreddits.add(Subreddit.fromMap(Map.from(s as Map)));
    }

    final pList = (m['posts'] as List<dynamic>?) ?? [];
    for (var p in pList) {
      posts.add(Post.fromMap(Map.from(p as Map)));
    }

    currentUser = m['currentUser'] as String?;

    _profiles.clear();
    final profs = (m['profiles'] as Map<dynamic, dynamic>?) ?? {};
    profs.forEach((k, v) {
      _profiles[k as String] = UserProfile.fromMap(Map.from(v as Map));
    });
  }

  List<Post> getPostsForSubreddit(String name) => posts.where((p) => p.subreddit == name).toList();

  Post? getPostById(String id) {
    try {
      return posts.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  Post createPost(String subreddit, String title, String body) {
    final author = currentUser ?? 'anonymous';
    final p = Post(id: _nextId(), subreddit: subreddit, author: author, title: title.isEmpty ? '(no title)' : title, body: body);
    posts.insert(0, p);
    saveToPrefs();
    return p;
  }

  void upvotePost(String id) {
    final p = getPostById(id);
    if (p != null) {
      p.votes++;
      saveToPrefs();
    }
  }

  void downvotePost(String id) {
    final p = getPostById(id);
    if (p != null) {
      p.votes--;
      saveToPrefs();
    }
  }

  void addComment(String postId, String body) {
    final p = getPostById(postId);
    if (p != null) {
      p.comments.add(Comment(id: _nextId(), body: body));
      saveToPrefs();
    }
  }

  // Simple user store: map username -> password (NOT secure, local demo only)
  final Map<String, String> _users = {};

  Future<void> init() async {
    // load from shared preferences
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('reddit_lite_data');
    if (saved != null) {
      try {
        final Map m = jsonDecode(saved) as Map;
        fromMap(m);
        final usersSaved = prefs.getString('reddit_lite_users');
        if (usersSaved != null) {
          final um = jsonDecode(usersSaved) as Map;
          _users.clear();
          um.forEach((k, v) => _users[k] = v as String);
        }
        return;
      } catch (_) {
        // fallthrough to seed
      }
    }

    // seed defaults
    subreddits.addAll([
      Subreddit(name: 'flutter', description: 'Flutter news and Q&A'),
      Subreddit(name: 'dartlang', description: 'Dart language discussion'),
      Subreddit(name: 'fun', description: 'Silly and fun posts'),
    ]);

    final p1 = Post(id: _nextId(), subreddit: 'flutter', author: 'demo', title: 'Welcome to Flutter', body: 'This is a simple Reddit-like demo.', votes: 3);
    final p2 = Post(id: _nextId(), subreddit: 'flutter', author: 'alice', title: 'State management', body: 'What do you use for state?', votes: 1);
    final p3 = Post(id: _nextId(), subreddit: 'dartlang', author: 'bob', title: 'Dart 2.x', body: 'Dart continues evolving!', votes: 2);
    posts.addAll([p1, p2, p3]);
    p1.comments.add(Comment(id: _nextId(), body: 'Nice demo!'));
    p2.comments.add(Comment(id: _nextId(), body: 'I use Provider'));

    // create demo users and profiles
    _users['demo'] = 'demo';
    _profiles['demo'] = UserProfile(username: 'demo', displayName: 'Demo User', avatarUrl: 'https://i.pravatar.cc/150?u=demo');
    _users['alice'] = 'alice';
    _profiles['alice'] = UserProfile(username: 'alice', displayName: 'Alice', avatarUrl: 'https://i.pravatar.cc/150?u=alice');
    _users['bob'] = 'bob';
    _profiles['bob'] = UserProfile(username: 'bob', displayName: 'Bob', avatarUrl: 'https://i.pravatar.cc/150?u=bob');
    currentUser = null;
    await saveToPrefs();
  }

  Future<void> saveToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('reddit_lite_data', jsonEncode(toMap()));
    await prefs.setString('reddit_lite_users', jsonEncode(_users));
  }

  bool register(String username, String password) {
    if (_users.containsKey(username)) return false;
    _users[username] = password;
    _profiles[username] = UserProfile(username: username, displayName: username, avatarUrl: 'https://i.pravatar.cc/150?u=$username');
    saveToPrefs();
    return true;
  }

  bool login(String username, String password) {
    final ok = _users[username] == password;
    if (ok) {
      currentUser = username;
      saveToPrefs();
    }
    return ok;
  }

  void logout() {
    currentUser = null;
    saveToPrefs();
  }

  UserProfile? getProfile(String username) => _profiles[username];

  void updateProfile(String username, {String? displayName, String? avatarUrl}) {
    final p = _profiles[username];
    if (p == null) return;
    if (displayName != null) p.displayName = displayName;
    if (avatarUrl != null) p.avatarUrl = avatarUrl;
    saveToPrefs();
  }

  /// Public view of profiles
  List<UserProfile> get allProfiles => _profiles.values.toList();
}

class UserProfile {
  final String username;
  String displayName;
  String avatarUrl;

  UserProfile({required this.username, required this.displayName, required this.avatarUrl});

  Map<String, dynamic> toMap() => {'username': username, 'displayName': displayName, 'avatarUrl': avatarUrl};

  factory UserProfile.fromMap(Map m) => UserProfile(username: m['username'] as String, displayName: m['displayName'] as String, avatarUrl: m['avatarUrl'] as String);
}

