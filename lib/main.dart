import 'package:flutter/material.dart';
import 'models.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await InMemoryRepository.instance.init();
  runApp(const RedditLiteApp());
}

class RedditLiteApp extends StatelessWidget {
  const RedditLiteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Reddit Lite',
      theme: ThemeData(
        primarySwatch: Colors.red,
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFFFF4500)), // reddit orange-red
        floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: Color(0xFFFF4500)),
        cardTheme: const CardThemeData(elevation: 2),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final repo = InMemoryRepository.instance;

  @override
  Widget build(BuildContext context) {
    if (repo.currentUser == null) return LoginPage(onLoggedIn: () => setState(() {}));
    return const SubredditListPage();
  }
}

class SubredditListPage extends StatelessWidget {
  const SubredditListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = InMemoryRepository.instance;

    return Scaffold(
      appBar: AppBar(title: const Text('Reddit Lite'), actions: [
        IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchPage())), icon: const Icon(Icons.search)),
        if (repos.currentUser != null)
          InkWell(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(username: repos.currentUser!))),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(children: [
                CircleAvatar(radius: 12, backgroundImage: NetworkImage(repos.getProfile(repos.currentUser!)?.avatarUrl ?? 'https://i.pravatar.cc/150?u=${repos.currentUser}')),
                const SizedBox(width: 8),
                Text('u/${repos.currentUser}'),
              ]),
            ),
          ),
        IconButton(
            onPressed: () {
              repos.logout();
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthGate()));
            },
            icon: const Icon(Icons.logout))
      ]),
      body: Container(
        color: Colors.grey[100],
        padding: const EdgeInsets.all(12),
        child: ListView.separated(
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemCount: repos.subreddits.length,
          itemBuilder: (context, i) {
            final s = repos.subreddits[i];
            return Material(
              borderRadius: BorderRadius.circular(8),
              color: Colors.white,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FeedPage(subreddit: s))),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    CircleAvatar(backgroundColor: Colors.red.shade400, child: Text(s.name[0].toUpperCase(), style: const TextStyle(color: Colors.white))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('r/${s.name}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 6),
                      Text(s.description, style: const TextStyle(color: Colors.black54)),
                    ])),
                    const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.black38)
                  ]),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  final VoidCallback? onLoggedIn;
  const LoginPage({super.key, this.onLoggedIn});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final userCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final repo = InMemoryRepository.instance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(controller: userCtrl, decoration: const InputDecoration(labelText: 'Username')),
            TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Password'), obscureText: true),
            const SizedBox(height: 12),
            Row(children: [
              ElevatedButton(
                  onPressed: () {
                    final ok = repo.login(userCtrl.text.trim(), passCtrl.text);
                    if (!ok) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid credentials')));
                      return;
                    }
                    widget.onLoggedIn?.call();
                  },
                  child: const Text('Login')),
              const SizedBox(width: 12),
              TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RegisterPage())),
                  child: const Text('Create account'))
            ])
          ],
        ),
      ),
    );
  }
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final userCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  final repo = InMemoryRepository.instance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Register')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(controller: userCtrl, decoration: const InputDecoration(labelText: 'Username')),
            TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Password'), obscureText: true),
            const SizedBox(height: 12),
            ElevatedButton(
                onPressed: () {
                  final ok = repo.register(userCtrl.text.trim(), passCtrl.text);
                  if (!ok) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('User already exists')));
                    return;
                  }
                  // auto-login
                  repo.login(userCtrl.text.trim(), passCtrl.text);
                  Navigator.pop(context);
                },
                child: const Text('Create'))
          ],
        ),
      ),
    );
  }
}

class FeedPage extends StatefulWidget {
  final Subreddit subreddit;
  const FeedPage({super.key, required this.subreddit});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  final repo = InMemoryRepository.instance;

  void _openCreatePost() async {
    final result = await showDialog<Post?>(
      context: context,
      builder: (ctx) {
        final titleCtrl = TextEditingController();
        final bodyCtrl = TextEditingController();
        return AlertDialog(
          title: const Text('Create Post'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(hintText: 'Title')),
              TextField(controller: bodyCtrl, decoration: const InputDecoration(hintText: 'Body')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
                onPressed: () {
                  final post = repo.createPost(widget.subreddit.name, titleCtrl.text, bodyCtrl.text);
                  Navigator.pop(ctx, post);
                },
                child: const Text('Post'))
          ],
        );
      },
    );

    if (result != null) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final posts = repo.getPostsForSubreddit(widget.subreddit.name);

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('r/${widget.subreddit.name}'), Text(widget.subreddit.description, style: const TextStyle(fontSize: 12))]),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(8),
        itemCount: posts.length,
        itemBuilder: (context, index) {
          final p = posts[index];
          final profile = repo.getProfile(p.author);
          return Card(
            child: InkWell(
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => PostPage(postId: p.id)));
                setState(() {});
              },
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Column(children: [
                    IconButton(icon: const Icon(Icons.arrow_upward), onPressed: () => setState(() => repo.upvotePost(p.id))),
                    Text('${p.votes}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    IconButton(icon: const Icon(Icons.arrow_downward), onPressed: () => setState(() => repo.downvotePost(p.id))),
                  ]),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      CircleAvatar(radius: 14, backgroundImage: NetworkImage(profile?.avatarUrl ?? 'https://i.pravatar.cc/150?u=${p.author}')),
                      const SizedBox(width: 8),
                      Text(profile?.displayName ?? p.author, style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(width: 8),
                      Text('· ${p.comments.length} comments', style: const TextStyle(color: Colors.black45, fontSize: 12)),
                    ]),
                    const SizedBox(height: 8),
                    Text(p.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(p.body, maxLines: 3, overflow: TextOverflow.ellipsis),
                  ]))
                ]),
              ),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(onPressed: _openCreatePost, child: const Icon(Icons.add)),
    );
  }
}

class PostPage extends StatefulWidget {
  final String postId;
  const PostPage({super.key, required this.postId});

  @override
  State<PostPage> createState() => _PostPageState();
}

class ProfilePage extends StatefulWidget {
  final String username;
  const ProfilePage({super.key, required this.username});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final repo = InMemoryRepository.instance;
  late final UserProfile? profile = repo.getProfile(widget.username);
  final nameCtrl = TextEditingController();
  final avatarCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    nameCtrl.text = profile?.displayName ?? widget.username;
    avatarCtrl.text = profile?.avatarUrl ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final isSelf = repo.currentUser == widget.username;
    return Scaffold(
      appBar: AppBar(title: Text(profile?.displayName ?? widget.username)),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            CircleAvatar(radius: 40, backgroundImage: NetworkImage(profile?.avatarUrl ?? '')),
            const SizedBox(height: 12),
            if (isSelf) ...[
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Display name')),
              TextField(controller: avatarCtrl, decoration: const InputDecoration(labelText: 'Avatar URL')),
              const SizedBox(height: 8),
              ElevatedButton(
                  onPressed: () {
                    repo.updateProfile(widget.username, displayName: nameCtrl.text.trim(), avatarUrl: avatarCtrl.text.trim());
                    setState(() {});
                  },
                  child: const Text('Save'))
            ] else ...[
              Text('u/${widget.username}', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
            ],
            const Divider(),
            const Align(alignment: Alignment.centerLeft, child: Text('Posts', style: TextStyle(fontWeight: FontWeight.bold))),
            Expanded(
              child: ListView(
                children: repo.posts.where((p) => p.author == widget.username).map((p) => ListTile(title: Text(p.title), subtitle: Text(p.body))).toList(),
              ),
            )
          ],
        ),
      ),
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final repo = InMemoryRepository.instance;
  final qCtrl = TextEditingController();
  List<Subreddit> subResults = [];
  List<UserProfile> userResults = [];

  void _search(String q) {
    final ql = q.toLowerCase();
    subResults = repo.subreddits.where((s) => s.name.toLowerCase().contains(ql) || s.description.toLowerCase().contains(ql)).toList();
    userResults = repo.allProfiles.where((u) => u.username.toLowerCase().contains(ql) || u.displayName.toLowerCase().contains(ql)).toList();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            TextField(controller: qCtrl, decoration: const InputDecoration(hintText: 'Search subreddits or users'), onChanged: _search),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                children: [
                  if (subResults.isNotEmpty) ...[
                    const Text('Communities', style: TextStyle(fontWeight: FontWeight.bold)),
                    ...subResults.map((s) => ListTile(title: Text('r/${s.name}'), subtitle: Text(s.description), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FeedPage(subreddit: s))))),
                  ],
                  if (userResults.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Text('People', style: TextStyle(fontWeight: FontWeight.bold)),
                    ...userResults.map((u) => ListTile(leading: CircleAvatar(backgroundImage: NetworkImage(u.avatarUrl)), title: Text(u.displayName), subtitle: Text('u/${u.username}'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(username: u.username))))),
                  ]
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}

class _PostPageState extends State<PostPage> {
  final repo = InMemoryRepository.instance;
  final commentCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final post = repo.getPostById(widget.postId);
    if (post == null) return Scaffold(body: const Center(child: Text('Post not found')));

    final authorProfile = repo.getProfile(post.author);
    return Scaffold(
      appBar: AppBar(title: Text(post.title)),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(radius: 20, backgroundImage: NetworkImage(authorProfile?.avatarUrl ?? 'https://i.pravatar.cc/150?u=${post.author}')),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(authorProfile?.displayName ?? post.author, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('u/${post.author}', style: const TextStyle(color: Colors.black54, fontSize: 12))
            ])
          ]),
          const SizedBox(height: 12),
          Text(post.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(post.body),
          const SizedBox(height: 12),
          Row(children: [
            IconButton(icon: const Icon(Icons.arrow_upward), onPressed: () => setState(() => repo.upvotePost(post.id))),
            Text('${post.votes}', style: const TextStyle(fontWeight: FontWeight.bold)),
            IconButton(icon: const Icon(Icons.arrow_downward), onPressed: () => setState(() => repo.downvotePost(post.id))),
            const SizedBox(width: 12),
            Text('${post.comments.length} comments', style: const TextStyle(color: Colors.black54))
          ]),
          const Divider(),
          const Align(alignment: Alignment.centerLeft, child: Text('Comments', style: TextStyle(fontWeight: FontWeight.bold))),
          Expanded(child: ListView(children: post.comments.map((c) => ListTile(title: Text(c.body))).toList())),
          Row(children: [
            Expanded(child: TextField(controller: commentCtrl, decoration: const InputDecoration(hintText: 'Add a comment'))),
            IconButton(icon: const Icon(Icons.send), onPressed: () {
              if (commentCtrl.text.trim().isEmpty) return;
              setState(() {
                repo.addComment(post.id, commentCtrl.text.trim());
                commentCtrl.clear();
              });
            })
          ])
        ]),
      ),
    );
  }
}
