import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const TwoPasswordApp());

const accent = Color(0xFFB7F36B);

class TwoPasswordApp extends StatefulWidget {
  const TwoPasswordApp({super.key});
  @override
  State<TwoPasswordApp> createState() => _AppState();
}

class _AppState extends State<TwoPasswordApp> {
  ThemeMode mode = ThemeMode.dark;
  ThemeData theme(Brightness b) {
    final dark = b == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      scaffoldBackgroundColor: dark ? const Color(0xFF10120F) : const Color(0xFFF5F6F2),
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: b,
        surface: dark ? const Color(0xFF1A1D19) : Colors.white),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: dark ? const Color(0xFF1A1D19) : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
    );
  }
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '2Password', debugShowCheckedModeBanner: false, themeMode: mode,
    theme: theme(Brightness.light), darkTheme: theme(Brightness.dark),
    home: VaultScreen(dark: mode == ThemeMode.dark,
      toggle: () => setState(() => mode = mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark)),
  );
}

enum Kind { login, card, note }
class Item {
  Item(this.title, this.user, this.secret, this.kind, this.color, {this.favorite = false, this.site = ''});
  final String title, user, secret, site;
  final Kind kind;
  final Color color;
  bool favorite;
}

class VaultScreen extends StatefulWidget {
  const VaultScreen({required this.dark, required this.toggle, super.key});
  final bool dark;
  final VoidCallback toggle;
  @override
  State<VaultScreen> createState() => _VaultState();
}

class _VaultState extends State<VaultScreen> {
  int tab = 0;
  String filter = 'All items', query = '';
  bool search = false;
  final items = <Item>[
    Item('Google', 'hello@example.com', 'demo-google-password', Kind.login, const Color(0xFF4285F4), favorite: true, site: 'google.com'),
    Item('GitHub', 'hexaghost-09', 'demo-github-password', Kind.login, const Color(0xFF999999), favorite: true, site: 'github.com'),
    Item('Netflix', 'viewer@example.com', 'demo-netflix-password', Kind.login, const Color(0xFFE50914), site: 'netflix.com'),
    Item('Travel card', '••••  ••••  ••••  2048', 'Demo card only', Kind.card, const Color(0xFF9C7BEA)),
    Item('Recovery notes', 'Personal', 'This is sample content for the demo.', Kind.note, const Color(0xFFE5A84B)),
  ];

  List<Item> get visible => items.where((e) {
    final q = e.title.toLowerCase().contains(query) || e.user.toLowerCase().contains(query);
    final f = switch (filter) {
      'Favorites' => e.favorite, 'Logins' => e.kind == Kind.login,
      'Cards' => e.kind == Kind.card, 'Notes' => e.kind == Kind.note, _ => true,
    };
    return q && f;
  }).toList();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: IndexedStack(index: tab, children: [_vault(), _generator(), _settings()])),
    floatingActionButton: tab == 0 ? FloatingActionButton(
      backgroundColor: accent, foregroundColor: const Color(0xFF17200F),
      onPressed: _add, child: const Icon(Icons.add_rounded, size: 28)) : null,
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab, onDestinationSelected: (v) => setState(() => tab = v),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.grid_view_rounded), label: 'Vault'),
        NavigationDestination(icon: Icon(Icons.auto_awesome_rounded), label: 'Generator'),
        NavigationDestination(icon: Icon(Icons.tune_rounded), label: 'Settings'),
      ]),
  );

  Widget _vault() {
    final c = Theme.of(context).colorScheme;
    final list = visible;
    return CustomScrollView(slivers: [
      SliverPadding(padding: const EdgeInsets.fromLTRB(22, 18, 22, 100),
        sliver: SliverList.list(children: [
          Row(children: [
            Container(width: 42, height: 42, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(14)),
              child: const Icon(Icons.key_rounded, color: Color(0xFF17200F))),
            const SizedBox(width: 12),
            Text('2Password', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.7)),
            const Spacer(),
            IconButton(onPressed: () => setState(() => search = !search), icon: Icon(search ? Icons.close : Icons.search_rounded)),
            IconButton(onPressed: widget.toggle, icon: Icon(widget.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined)),
          ]),
          const SizedBox(height: 28),
          Text('YOUR PRIVATE SPACE', style: TextStyle(color: c.onSurface.withValues(alpha: .48), fontSize: 11, letterSpacing: 1.8, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('Everything,\nunder control.', style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800, height: 1.04, letterSpacing: -1.4)),
          const SizedBox(height: 20),
          _notice(),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _stat('TOTAL ITEMS', items.length.toString(), Icons.inventory_2_outlined)),
            const SizedBox(width: 12),
            Expanded(child: _stat('FAVORITES', items.where((e) => e.favorite).length.toString(), Icons.star_outline_rounded)),
          ]),
          if (search) ...[
            const SizedBox(height: 16),
            TextField(autofocus: true, onChanged: (v) => setState(() => query = v.toLowerCase()),
              decoration: const InputDecoration(hintText: 'Search demo vault', prefixIcon: Icon(Icons.search_rounded))),
          ],
          const SizedBox(height: 24),
          Row(children: [
            Text('Your vault', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const Spacer(),
            Text(list.length.toString() + ' ITEMS', style: TextStyle(color: c.onSurface.withValues(alpha: .45), fontSize: 10, letterSpacing: 1.3, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 14),
          SizedBox(height: 38, child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final f in ['All items', 'Favorites', 'Logins', 'Cards', 'Notes'])
              Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(
                label: Text(f), selected: filter == f, showCheckmark: false,
                onSelected: (_) => setState(() => filter = f))),
          ])),
          const SizedBox(height: 12),
          if (list.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('No matching items'))),
          for (final item in list) Padding(padding: const EdgeInsets.only(bottom: 10), child: _tile(item)),
        ])),
    ]);
  }

  Widget _notice() => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: widget.dark ? const Color(0xFF252C20) : const Color(0xFFE8EEDC),
      borderRadius: BorderRadius.circular(18), border: Border.all(color: accent.withValues(alpha: .25))),
    child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(Icons.science_outlined, color: accent), SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Demo vault', style: TextStyle(fontWeight: FontWeight.w800)), SizedBox(height: 3),
        Text('Sample data only. Nothing here is encrypted or saved. Never enter real passwords.', style: TextStyle(fontSize: 12, height: 1.4)),
      ])),
    ]),
  );

  Widget _stat(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(18)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, size: 18, color: accent), const SizedBox(height: 13),
      Text(value, style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 2),
      Text(label, style: TextStyle(fontSize: 9, letterSpacing: 1.2, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .48), fontWeight: FontWeight.w700)),
    ]),
  );

  Widget _tile(Item e) {
    final icon = switch (e.kind) { Kind.login => Icons.language_rounded, Kind.card => Icons.credit_card_rounded, Kind.note => Icons.sticky_note_2_outlined };
    return Material(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(18),
      child: InkWell(borderRadius: BorderRadius.circular(18), onTap: () => _details(e),
        child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: e.color.withValues(alpha: .14), borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: e.color)),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.title, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 4),
            Text(e.user, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .5))),
          ])),
          IconButton(onPressed: () => setState(() => e.favorite = !e.favorite),
            icon: Icon(e.favorite ? Icons.star_rounded : Icons.star_outline_rounded, color: e.favorite ? accent : null, size: 21)),
          const Icon(Icons.chevron_right_rounded, size: 19),
        ]))),
    );
  }

  Widget _generator() => const GeneratorPanel();

  Widget _settings() => ListView(padding: const EdgeInsets.fromLTRB(22, 26, 22, 30), children: [
    Text('Settings', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
    const SizedBox(height: 8), const Text('Make 2Password feel like yours.'),
    const SizedBox(height: 26),
    _setting(Icons.palette_outlined, 'Appearance', widget.dark ? 'Dark theme' : 'Light theme', widget.toggle),
    _setting(Icons.lock_outline_rounded, 'Vault security', 'Not available in this demo'),
    _setting(Icons.cloud_off_outlined, 'Storage & sync', 'Local demo · No account'),
    _setting(Icons.info_outline_rounded, 'About 2Password', 'Version 0.0.1 · Demo'),
    const SizedBox(height: 18), _notice(),
    const SizedBox(height: 20),
    const Text('Built for privacy. Security features are not implemented yet.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
  ]);

  Widget _setting(IconData icon, String title, String sub, [VoidCallback? action]) => ListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 5),
    leading: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(13)), child: Icon(icon, size: 20)),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(sub, style: const TextStyle(fontSize: 12)), trailing: const Icon(Icons.chevron_right_rounded), onTap: action,
  );

  void _details(Item item) => showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true,
    builder: (_) => EntryDetails(item: item));

  void _add() {
    final title = TextEditingController(), user = TextEditingController();
    showDialog<void>(context: context, builder: (d) => AlertDialog(
      title: const Text('Add demo item'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('This item exists only in memory and disappears when the app closes.', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 14),
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Item name')),
        const SizedBox(height: 10),
        TextField(controller: user, decoration: const InputDecoration(labelText: 'Username / email')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
        FilledButton(onPressed: () {
          if (title.text.trim().isEmpty) return;
          setState(() => items.insert(0, Item(title.text.trim(), user.text.trim().isEmpty ? 'Demo item' : user.text.trim(), 'demo-only', Kind.login, const Color(0xFF6CA8A0))));
          Navigator.pop(d);
        }, child: const Text('Add item')),
      ],
    ));
  }
}

class EntryDetails extends StatefulWidget {
  const EntryDetails({required this.item, super.key});
  final Item item;
  @override
  State<EntryDetails> createState() => _EntryDetailsState();
}
class _EntryDetailsState extends State<EntryDetails> {
  bool reveal = false;
  @override
  Widget build(BuildContext context) {
    final e = widget.item;
    return Padding(padding: EdgeInsets.fromLTRB(22, 10, 22, MediaQuery.of(context).viewInsets.bottom + 30),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(e.title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6), Text(e.site.isEmpty ? 'DEMO ITEM' : e.site, style: const TextStyle(fontSize: 10, letterSpacing: 1.4, color: Colors.grey)),
        const SizedBox(height: 24), _field(context, 'USERNAME', e.user),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: _field(context, 'SAMPLE SECRET', reveal ? e.secret : '••••••••••••')),
          IconButton(onPressed: () => setState(() => reveal = !reveal), icon: Icon(reveal ? Icons.visibility_off_outlined : Icons.visibility_outlined)),
        ]),
        const SizedBox(height: 18), const Text('Demo content only — this is not a secure vault.', style: TextStyle(fontSize: 12, color: Colors.orange)),
      ]));
  }
  Widget _field(BuildContext context, String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(fontSize: 10, letterSpacing: 1.3, color: Colors.grey, fontWeight: FontWeight.w700)),
    const SizedBox(height: 7),
    Row(children: [
      Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
      IconButton(onPressed: () {
        Clipboard.setData(ClipboardData(text: value));
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied demo text')));
      }, icon: const Icon(Icons.copy_rounded, size: 18)),
    ]),
  ]);
}

class GeneratorPanel extends StatefulWidget {
  const GeneratorPanel({super.key});
  @override
  State<GeneratorPanel> createState() => _GeneratorState();
}
class _GeneratorState extends State<GeneratorPanel> {
  int length = 20;
  bool numbers = true, symbols = true;
  String password = 'Tap generate to create a demo password';
  void generate() {
    const letters = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ';
    const nums = '23456789', syms = r'!@#$%&*_-+=?';
    final pool = letters + (numbers ? nums : '') + (symbols ? syms : '');
    final random = Random.secure();
    setState(() => password = List.generate(length, (_) => pool[random.nextInt(pool.length)]).join());
  }
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(22, 26, 22, 30), children: [
    Text('Password\ngenerator', style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1.2, height: 1.05)),
    const SizedBox(height: 8), const Text('Create a strong password for your next account.'),
    const SizedBox(height: 30),
    Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GENERATED PASSWORD', style: TextStyle(fontSize: 10, letterSpacing: 1.4, color: Colors.grey, fontWeight: FontWeight.w700)),
        const SizedBox(height: 15),
        SelectableText(password, style: const TextStyle(fontSize: 17, height: 1.5, fontWeight: FontWeight.w700, letterSpacing: .4)),
        const SizedBox(height: 15),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: generate, icon: const Icon(Icons.refresh_rounded), label: const Text('Generate'))),
          const SizedBox(width: 8),
          IconButton.filledTonal(onPressed: () {
            if (password.startsWith('Tap generate')) return;
            Clipboard.setData(ClipboardData(text: password));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied demo password')));
          }, icon: const Icon(Icons.copy_rounded)),
        ]),
      ])),
    const SizedBox(height: 28),
    Row(children: [const Text('Password length', style: TextStyle(fontWeight: FontWeight.w700)), const Spacer(), Text('$length characters', style: const TextStyle(color: accent))]),
    Slider(value: length.toDouble(), min: 8, max: 48, divisions: 40, onChanged: (v) => setState(() => length = v.round())),
    SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Include numbers'), value: numbers, onChanged: (v) => setState(() => numbers = v)),
    SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Include symbols'), value: symbols, onChanged: (v) => setState(() => symbols = v)),
    const SizedBox(height: 12), const Text('Generator preview only. Generated values are not saved to a vault.', style: TextStyle(fontSize: 12, color: Colors.orange)),
  ]);
}
