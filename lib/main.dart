import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_autofill_service/flutter_autofill_service.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'app_update_service.dart';
import 'autofill_matching.dart';
import 'password_strength.dart';

import 'totp_service.dart';
import 'vault_service.dart';
import 'platform/platform_profile.dart';
import 'platform/platform_navigation_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // System UI overlays are a mobile concern. Calling this channel on web or
  // desktop can throw MissingPluginException during startup.
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
    );
  }
  runApp(const TwoPasswordApp());
}

@pragma('vm:entry-point')
void autofillEntryPoint() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TwoPasswordApp(autofillMode: true));
}

const accent = Color(0xFFB7F36B);

Future<Uint8List?> _readPickedFileBytes(PlatformFile file) async {
  try {
    return await file.readAsBytes();
  } catch (_) {
    return null;
  }
}

bool isIdleLockExpired(DateTime lastInteraction, DateTime now) =>
    now.difference(lastInteraction) >= const Duration(minutes: 5);

class TwoPasswordApp extends StatefulWidget {
  const TwoPasswordApp({
    super.key,
    this.service,
    this.clock,
    this.autofillMode = false,
  });
  final VaultService? service;
  final bool autofillMode;
  // Injectable wall clock keeps lifecycle timeout tests deterministic.
  final DateTime Function()? clock;
  @override
  State<TwoPasswordApp> createState() => _AppState();
}

class _AppState extends State<TwoPasswordApp> with WidgetsBindingObserver {
  late final VaultService service;
  Timer? _idleTimer;
  DateTime? _lastInteractionAt;
  int _idleTimeoutMinutes = 5;
  bool? _showOnboarding;
  Duration get _idleLimit => Duration(minutes: _idleTimeoutMinutes);
  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    service = widget.service ?? VaultService();
    service.addListener(_handleServiceChange);
    service.initialize();
    // Injected services are used by tests and embedding hosts; keep their
    // startup deterministic and leave first-run onboarding to the normal app.
    if (widget.autofillMode || widget.service != null) {
      _showOnboarding = false;
    } else {
      service
          .shouldShowOnboarding()
          .then((show) {
            if (mounted) setState(() => _showOnboarding = show);
          })
          .catchError((_) {
            if (mounted) setState(() => _showOnboarding = false);
          });
    }
    service
        .getIdleTimeoutMinutes()
        .then((minutes) {
          if (!mounted) return;
          _idleTimeoutMinutes = minutes;
          _scheduleIdleLock();
        })
        .catchError((_) {});
  }

  void _handleServiceChange() {
    if (service.isUnlocked) {
      _lastInteractionAt ??= _now();
      _scheduleIdleLock();
    } else {
      _idleTimer?.cancel();
      _lastInteractionAt = null;
    }
  }

  void _updateIdleTimeout(int minutes) {
    _idleTimeoutMinutes = minutes;
    _lastInteractionAt = _now();
    _scheduleIdleLock();
    if (mounted) setState(() {});
  }

  void _resetIdleTimer() {
    if (!service.isUnlocked) return;
    _lastInteractionAt = _now();
    _scheduleIdleLock();
  }

  void _scheduleIdleLock() {
    _idleTimer?.cancel();
    if (!service.isUnlocked) return;
    final lastInteraction = _lastInteractionAt ?? _now();
    final remaining = _idleLimit - _now().difference(lastInteraction);
    if (remaining <= Duration.zero) {
      service.lock();
      return;
    }
    _idleTimer = Timer(remaining, () {
      if (!service.isUnlocked) return;
      if (_now().difference(lastInteraction) >= _idleLimit) {
        service.lock();
      } else {
        _scheduleIdleLock();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _clearExpiredSensitiveClipboard();
      if (service.isUnlocked) {
        final lastInteraction = _lastInteractionAt;
        if (lastInteraction != null &&
            _now().difference(lastInteraction) >= _idleLimit) {
          service.lock();
        } else {
          _scheduleIdleLock();
        }
      }
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      // Android may suspend Dart timers in the background. Check wall-clock
      // elapsed time on resume instead of depending on a background timer.
      _idleTimer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _idleTimer?.cancel();
    service.removeListener(_handleServiceChange);
    service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _resetIdleTimer(),
    child: AnimatedBuilder(
      animation: service,
      builder: (context, _) => MaterialApp(
        title: '2Password',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          platform: defaultTargetPlatform,
          pageTransitionsTheme: const PageTransitionsTheme(
            builders: {
              TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
              TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
            },
          ),
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF10120F),
          colorScheme: ColorScheme.fromSeed(
            seedColor: accent,
            brightness: Brightness.dark,
            surface: const Color(0xFF1A1D19),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: const Color(0xFF1A1D19),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
            systemNavigationBarContrastEnforced: false,
          ),
          child: child ?? const SizedBox.shrink(),
        ),
        home: !service.isReady || _showOnboarding == null
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : _showOnboarding == true
            ? OnboardingScreen(
                onComplete: () async {
                  await service.completeOnboarding();
                  if (mounted) setState(() => _showOnboarding = false);
                },
              )
            : service.isUnlocked
            ? VaultHome(service: service, autofillMode: widget.autofillMode)
            : AccessScreen(service: service),
      ),
    ),
  );
}

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({required this.onComplete, super.key});
  final Future<void> Function() onComplete;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Spacer(),
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.key_rounded,
                color: Color(0xFF17200F),
                size: 30,
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'Welcome to 2Password',
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            const Text(
              'A private password vault that stays on your device.',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 28),
            const _IntroCard(
              icon: Icons.lock_outline,
              title: 'Encrypted by design',
              detail: 'Your vault is protected with your master password.',
            ),
            const _IntroCard(
              icon: Icons.phonelink_lock,
              title: 'Your device, your control',
              detail: 'No account and no cloud sync are required.',
            ),
            const _IntroCard(
              icon: Icons.shield_outlined,
              title: 'Passwords and authenticator codes',
              detail: 'Keep logins and one-time codes in your encrypted vault.',
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onComplete,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: const Color(0xFF17200F),
                  padding: const EdgeInsets.all(16),
                ),
                child: const Text('Get started'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({
    required this.icon,
    required this.title,
    required this.detail,
  });
  final IconData icon;
  final String title, detail;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: accent),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class AccessScreen extends StatefulWidget {
  const AccessScreen({required this.service, super.key});
  final VaultService service;
  @override
  State<AccessScreen> createState() => _AccessState();
}

class _AccessState extends State<AccessScreen> {
  final pass = TextEditingController(), confirm = TextEditingController();
  bool busy = false, reveal = false;
  String? error;
  Timer? _lockoutTimer;
  int _lockoutSeconds = 0;

  @override
  void initState() {
    super.initState();
    _refreshLockout();
    _lockoutTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _refreshLockout(),
    );
  }

  Future<void> _refreshLockout() async {
    final remaining = await widget.service.unlockLockoutRemaining;
    if (!mounted) return;
    final seconds = remaining.inMilliseconds <= 0
        ? 0
        : (remaining.inMilliseconds / 1000).ceil();
    if (seconds != _lockoutSeconds) {
      setState(() => _lockoutSeconds = seconds);
    }
  }

  Future<void> resetThisDeviceVault() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset this device?'),
        content: const Text(
          'This permanently deletes the encrypted vault and its biometric unlock key stored on this device. All passwords, notes, passkeys, and authenticator secrets on this device will be lost. This cannot be undone. An encrypted backup can be restored later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete vault'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.service.resetVault();
      pass.clear();
      confirm.clear();
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not completely reset this device.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    pass.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> recoverFromBackup() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['2pvault'],
    );
    if (picked == null) return;
    final bytes = await _readPickedFileBytes(picked);
    if (bytes == null) {
      if (mounted)
        setState(() => error = 'Could not read the selected backup file.');
      return;
    }
    final backup = utf8.decode(bytes);
    final backupPassword = TextEditingController();
    final newPassword = TextEditingController();
    final confirmPassword = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Recover your vault'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Decrypt your backup, then protect the recovered vault with a new master password.',
              ),
              const SizedBox(height: 14),
              TextField(
                controller: backupPassword,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Backup password'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: newPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New master password',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm new master password',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (newPassword.text.length < 12 ||
                  newPassword.text != confirmPassword.text ||
                  backupPassword.text.isEmpty)
                return;
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Recover vault'),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) {
      setState(() {
        busy = true;
        error = null;
      });
      try {
        await widget.service.recoverEncryptedBackup(
          backup: backup,
          backupPassword: backupPassword.text,
          newMasterPassword: newPassword.text,
        );
      } catch (_) {
        if (mounted)
          setState(
            () => error =
                'Recovery failed. Check the backup file and both passwords.',
          );
      } finally {
        if (mounted) setState(() => busy = false);
      }
    }
    backupPassword.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
  }

  Future<void> submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (widget.service.hasVault) {
        if (!await widget.service.unlock(pass.text)) {
          final remaining = await widget.service.unlockLockoutRemaining;
          error = remaining > Duration.zero
              ? 'Too many incorrect attempts. Try again in ${remaining.inSeconds.ceil()} seconds.'
              : 'Incorrect master password.';
          await _refreshLockout();
        }
      } else if (pass.text.length < 12) {
        error = 'Use at least 12 characters.';
      } else if (pass.text != confirm.text) {
        error = 'Passwords do not match.';
      } else {
        await widget.service.createVault(pass.text);
      }
    } catch (_) {
      error = 'Could not create or unlock the vault.';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final setup = !widget.service.hasVault;
    final lockedOut = _lockoutSeconds > 0;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(26),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.key_rounded,
                      color: Color(0xFF17200F),
                      size: 29,
                    ),
                  ),
                  const SizedBox(height: 34),
                  Text(
                    setup ? 'Your vault.\nYour keys.' : 'Welcome\nback.',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.02,
                      letterSpacing: -1.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    setup
                        ? 'Create a master password to encrypt your private vault on this device.'
                        : 'Unlock your encrypted vault.',
                    style: const TextStyle(color: Colors.white70, height: 1.5),
                  ),
                  const SizedBox(height: 28),
                  TextField(
                    controller: pass,
                    obscureText: !reveal,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'Master password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => reveal = !reveal),
                        icon: Icon(
                          reveal ? Icons.visibility_off : Icons.visibility,
                        ),
                      ),
                    ),
                  ),
                  if (setup) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: confirm,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: const InputDecoration(
                        labelText: 'Confirm master password',
                        prefixIcon: Icon(Icons.verified_user_outlined),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'At least 12 characters. There is no password reset: losing it means losing access to this vault.',
                      style: TextStyle(
                        color: Colors.orange,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ],
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: busy || lockedOut ? null : submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: const Color(0xFF17200F),
                        padding: const EdgeInsets.all(16),
                      ),
                      child: busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              setup
                                  ? 'Create encrypted vault'
                                  : lockedOut
                                  ? 'Try again in ${_lockoutSeconds}s'
                                  : 'Unlock vault',
                            ),
                    ),
                  ),
                  if (!setup &&
                      PlatformProfile.of(context).supportsBiometrics) ...[
                    const SizedBox(height: 12),
                    FutureBuilder<bool>(
                      future: widget.service.biometricUnlockEnabled,
                      builder: (context, snapshot) => snapshot.data == true
                          ? SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: busy || lockedOut
                                    ? null
                                    : () async {
                                        setState(() {
                                          busy = true;
                                          error = null;
                                        });
                                        final ok = await widget.service
                                            .unlockWithBiometrics();
                                        if (mounted)
                                          setState(() {
                                            busy = false;
                                            if (!ok)
                                              error =
                                                  'Biometric unlock was cancelled or unavailable.';
                                          });
                                      },
                                icon: const Icon(Icons.fingerprint),
                                label: const Text('Unlock with biometrics'),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                  if (!setup && lockedOut) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: Text(
                        'Unlock temporarily disabled · ${_lockoutSeconds}s remaining',
                        style: const TextStyle(
                          color: Colors.orangeAccent,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton.icon(
                      onPressed: busy ? null : recoverFromBackup,
                      icon: const Icon(Icons.restore),
                      label: const Text('Restore from encrypted backup'),
                    ),
                  ),
                  if (!setup) ...[
                    const SizedBox(height: 2),
                    Center(
                      child: TextButton(
                        onPressed: busy ? null : resetThisDeviceVault,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text(
                          'Reset vault on this device',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  const Center(
                    child: Text(
                      'Stored on this device · No account · No cloud sync',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class VaultHome extends StatefulWidget {
  const VaultHome({
    required this.service,
    this.autofillMode = false,
    super.key,
  });
  final VaultService service;
  final bool autofillMode;
  @override
  State<VaultHome> createState() => _VaultHomeState();
}

class _VaultHomeState extends State<VaultHome> with WidgetsBindingObserver {
  int tab = 0;
  bool _autofillResponded = false;
  bool _checkingAutofill = false;
  final Set<String> _selectedEntryIds = <String>{};
  bool get _selectionMode => _selectedEntryIds.isNotEmpty;

  void _toggleEntrySelection(String id) {
    setState(() {
      if (!_selectedEntryIds.add(id)) _selectedEntryIds.remove(id);
    });
  }

  void _selectAllVisible() {
    setState(() {
      final ids = visible.map((entry) => entry['id'] as String).toSet();
      if (ids.isNotEmpty && ids.every((id) => _selectedEntryIds.contains(id))) {
        _selectedEntryIds.removeAll(ids);
      } else {
        _selectedEntryIds.addAll(ids);
      }
    });
  }

  Future<void> _deleteSelectedEntries() async {
    final ids = _selectedEntryIds.toList(growable: false);
    if (ids.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Move ${ids.length} items to Trash?'),
        content: const Text('You can restore these items from Trash later.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Move to Trash'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.service.deleteEntries(ids);
      if (!mounted) return;
      setState(_selectedEntryIds.clear);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${ids.length} items moved to Trash.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not move the selected items to Trash.'),
        ),
      );
    }
  }

  Future<void> _setSelectedFavorites(bool favorite) async {
    final ids = _selectedEntryIds.toList(growable: false);
    if (ids.isEmpty) return;
    try {
      await widget.service.setEntriesFavorite(ids, favorite);
      if (mounted) {
        setState(_selectedEntryIds.clear);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              favorite
                  ? 'Items added to Favorites.'
                  : 'Items removed from Favorites.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update the selected items.')),
        );
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _respondToAutofill());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !widget.autofillMode) {
      // MainActivity can receive multiple Android save intents in one session.
      _autofillResponded = false;
      _respondToAutofill();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String _cleanAutofillValue(String? value) {
    if (value == null || value == 'null') return '';
    return value;
  }

  Future<void> _handleAutofillSaveRequest(
    AutofillService autofill,
    AutofillMetadata metadata,
    SaveInfoMetadata saveInfo,
  ) async {
    final domain = metadata.focusedWebDomain;
    final verifiedWebsite = metadata.isWebOrigin && domain?.dalVerified == true
        ? domain!.domain
        : '';
    final trustedPackage = metadata.appIdTrusted && !metadata.appIsBrowser
        ? (metadata.appId ?? '')
        : '';
    final suggestedTitle = verifiedWebsite.isNotEmpty
        ? verifiedWebsite
        : trustedPackage.isNotEmpty
        ? trustedPackage
        : 'New login';
    final title = TextEditingController(text: suggestedTitle);
    final username = TextEditingController(
      text: _cleanAutofillValue(saveInfo.username),
    );
    final password = TextEditingController(
      text: _cleanAutofillValue(saveInfo.password),
    );
    final website = TextEditingController(text: verifiedWebsite);
    final appPackage = TextEditingController(text: trustedPackage);
    final form = GlobalKey<FormState>();
    try {
      final accepted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Save login to 2Password?'),
          content: SingleChildScrollView(
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Review the details before saving. Nothing is stored until you confirm.',
                  ),
                  if (metadata.isWebOrigin && verifiedWebsite.isEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'This website could not be verified by Android. Check the destination carefully; its address has been left blank.',
                      style: TextStyle(
                        color: Colors.orangeAccent,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  if (!metadata.isWebOrigin && trustedPackage.isEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'The app identity was not verified. Check the destination carefully before saving.',
                      style: TextStyle(
                        color: Colors.orangeAccent,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: title,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: 'Entry name'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a name'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: username,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Username / email',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: password,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(labelText: 'Password'),
                    validator: (value) =>
                        (value == null || value.isEmpty) &&
                            username.text.trim().isEmpty
                        ? 'Enter a username or password'
                        : null,
                  ),
                  AnimatedBuilder(
                    animation: password,
                    builder: (context, _) => Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: PasswordStrengthIndicator(password: password.text),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: website,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Website (optional)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: appPackage,
                    decoration: const InputDecoration(
                      labelText: 'Android app package (optional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Don’t save'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Save securely'),
            ),
          ],
        ),
      );
      if (accepted == true && mounted) {
        await widget.service.addEntry(
          title: title.text.trim(),
          username: username.text.trim(),
          password: password.text,
          notes: '',
          category: 'Uncategorized',
          type: 'login',
          fields: {
            'username': username.text.trim(),
            'password': password.text,
            'website': website.text.trim(),
            'appPackage': appPackage.text.trim(),
            'notes': '',
          },
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Login saved securely in your vault.'),
            ),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save this login. Your vault was not changed.',
            ),
          ),
        );
      }
    } finally {
      title.dispose();
      username.dispose();
      password.dispose();
      website.dispose();
      appPackage.dispose();
      try {
        await autofill.onSaveComplete();
      } catch (_) {
        // Do not log save-request metadata or credential values.
      }
    }
  }

  List<Map<String, dynamic>> _matchingAutofillEntries(
    AutofillMetadata? metadata,
  ) {
    if (metadata == null) return [];
    final logins = widget.service.entries
        .where((entry) => entry['type'] == null || entry['type'] == 'login')
        .toList();
    if (metadata.isWebOrigin) {
      final domain = metadata.focusedWebDomain;
      if (domain == null || !domain.dalVerified) return [];
      return logins
          .where((entry) {
            final fields = Map<String, dynamic>.from(
              (entry['fields'] as Map?) ?? const {},
            );
            return matchesVerifiedWebDomain(
              (fields['website'] ?? entry['website'] ?? '').toString(),
              domain.domain,
            );
          })
          .take(10)
          .toList();
    }
    if (metadata.appIdTrusted &&
        !metadata.appIsBrowser &&
        metadata.appId != null) {
      return logins
          .where((entry) {
            final fields = Map<String, dynamic>.from(
              (entry['fields'] as Map?) ?? const {},
            );
            return matchesTrustedAppPackage(
              (fields['appPackage'] ?? '').toString(),
              metadata.appId!,
            );
          })
          .take(10)
          .toList();
    }
    return [];
  }

  Future<Map<String, dynamic>?> _chooseAutofillEntry(
    List<Map<String, dynamic>> entries,
  ) => showDialog<Map<String, dynamic>>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Choose a login'),
      content: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.45,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final entry in entries)
              ListTile(
                title: Text(entry['title']?.toString() ?? 'Login'),
                subtitle: Text(entry['username']?.toString() ?? ''),
                onTap: () => Navigator.pop(dialogContext, entry),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );

  Future<void> _respondToAutofill() async {
    if (PlatformProfile.currentPlatform != AppPlatform.android ||
        _autofillResponded ||
        _checkingAutofill ||
        !mounted ||
        !widget.service.isUnlocked)
      return;
    _checkingAutofill = true;
    try {
      final autofill = AutofillService();
      final metadata = await autofill.autofillMetadata;
      final saveInfo = metadata?.saveInfo;
      if (saveInfo != null && metadata != null) {
        _autofillResponded = true;
        await _handleAutofillSaveRequest(autofill, metadata, saveInfo);
        return;
      }
      if (!widget.autofillMode) return;
      final automatic = await autofill.fillRequestedAutomatic;
      final interactive = await autofill.fillRequestedInteractive;
      if (!automatic && !interactive) return;
      _autofillResponded = true;
      final matches = _matchingAutofillEntries(metadata);
      if (matches.isEmpty) {
        await autofill.resultWithDatasets(null);
        return;
      }
      if (interactive) {
        final selected = await _chooseAutofillEntry(matches);
        if (selected == null) {
          await autofill.resultWithDatasets(null);
          return;
        }
        await autofill.resultWithDataset(
          id: selected['id']?.toString(),
          label: selected['title']?.toString() ?? 'Login',
          username: selected['username']?.toString() ?? '',
          password: selected['password']?.toString() ?? '',
        );
        return;
      }
      final datasets = matches
          .map(
            (entry) => PwDataset(
              id: entry['id']?.toString(),
              label: entry['title']?.toString() ?? 'Login',
              username: entry['username']?.toString() ?? '',
              password: entry['password']?.toString() ?? '',
            ),
          )
          .toList();
      await autofill.resultWithDatasets(datasets);
    } catch (_) {
      // Never log or expose credential data when an Autofill request fails.
    } finally {
      _checkingAutofill = false;
    }
  }

  String query = '';
  bool favorites = false;
  String selectedCategory = 'All';
  List<String> get categories {
    final values =
        widget.service.entries
            .map((entry) => (entry['category'] as String?) ?? 'Uncategorized')
            .toSet()
            .toList()
          ..sort();
    return ['All', ...values];
  }

  List<Map<String, dynamic>> get visible => widget.service.entries
      .where(
        (e) =>
            (e['title'].toString() +
                    ' ' +
                    e['username'].toString() +
                    ' ' +
                    (e['category'] ?? 'Uncategorized').toString() +
                    ' ' +
                    jsonEncode(e['fields'] ?? {}))
                .toLowerCase()
                .contains(query.toLowerCase()) &&
            (!favorites || e['favorite'] == true) &&
            (selectedCategory == 'All' ||
                (e['category'] ?? 'Uncategorized') == selectedCategory),
      )
      .toList();

  @override
  Widget build(BuildContext context) {
    final profile = PlatformProfile.of(context);
    final isWindows = profile.platform == AppPlatform.windows;
    final pages = [
      isWindows ? _windowsVault() : _vault(),
      const GeneratorPanel(),
      _authenticator(),
      PasswordMonitorPage(service: widget.service),
      _settings(),
    ];

    return PlatformNavigationShell(
      profile: profile,
      selectedIndex: tab,
      onDestinationSelected: (value) => setState(() => tab = value),
      pages: pages,
      floatingActionButton: tab == 0
          ? FloatingActionButton(
              backgroundColor: accent,
              foregroundColor: const Color(0xFF17200F),
              onPressed: _add,
              child: const Icon(Icons.add_rounded),
            )
          : null,
    );
  }

  Widget _windowsVault() {
    final entries = visible;
    final total = widget.service.entries.length;
    final favoriteCount = widget.service.entries
        .where((entry) => entry['favorite'] == true)
        .length;
    return fluent.ScaffoldPage(
      header: fluent.PageHeader(
        title: const Text('Vault'),
        commandBar: fluent.CommandBar(
          primaryItems: [
            fluent.CommandBarButton(
              icon: const Icon(Icons.add_rounded),
              label: const Text('New item'),
              onPressed: _add,
            ),
            fluent.CommandBarButton(
              icon: const Icon(Icons.notifications_none_rounded),
              label: const Text('Notifications'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => NotificationsPage(service: widget.service),
                ),
              ),
            ),
            fluent.CommandBarButton(
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Trash'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => TrashPage(service: widget.service),
                ),
              ),
            ),
          ],
        ),
      ),
      content: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 1100
              ? 3
              : constraints.maxWidth >= 720
              ? 2
              : 1;
          return ListView(
            padding: const EdgeInsets.fromLTRB(28, 8, 28, 32),
            children: [
              const Text(
                'Your passwords, notes and identities.',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: _windowsMetric(
                      'Saved items',
                      total.toString(),
                      Icons.key_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _windowsMetric(
                      'Favorites',
                      favoriteCount.toString(),
                      Icons.star_outline_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _windowsMetric(
                      'In trash',
                      widget.service.deletedEntries.length.toString(),
                      Icons.delete_outline_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              fluent.TextBox(
                placeholder: 'Search your vault',
                onChanged: (value) => setState(() => query = value),
                prefix: const Padding(
                  padding: EdgeInsets.only(left: 10),
                  child: Icon(fluent.FluentIcons.search, size: 16),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final category in categories)
                    category == selectedCategory
                        ? fluent.FilledButton(
                            onPressed: () =>
                                setState(() => selectedCategory = category),
                            child: Text(category),
                          )
                        : fluent.Button(
                            onPressed: () =>
                                setState(() => selectedCategory = category),
                            child: Text(category),
                          ),
                  favorites
                      ? fluent.FilledButton(
                          onPressed: () => setState(() => favorites = false),
                          child: const Text('Favorites'),
                        )
                      : fluent.Button(
                          onPressed: () => setState(() => favorites = true),
                          child: const Text('Favorites'),
                        ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Text(
                    'All items',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  Text(
                    '${entries.length} items',
                    style: const TextStyle(color: Colors.white54),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (entries.isEmpty)
                Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1D1A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 36,
                        color: Colors.white54,
                      ),
                      SizedBox(height: 12),
                      Text('No matching items'),
                      SizedBox(height: 6),
                      Text(
                        'Try another search or add a new item.',
                        style: TextStyle(color: Colors.white54),
                      ),
                    ],
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 88,
                  ),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    final id = entry['id'] as String;
                    final selected = _selectedEntryIds.contains(id);
                    final type = entry['type']?.toString() ?? 'login';
                    final icon = _itemIcon(type);
                    return Material(
                      color: selected
                          ? const Color(0xFF293322)
                          : const Color(0xFF1B1D1A),
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _selectionMode
                            ? _toggleEntrySelection(id)
                            : _details(entry),
                        onLongPress: () => _toggleEntrySelection(id),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: .12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(icon, color: accent, size: 20),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry['title']?.toString() ?? 'Untitled',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _itemSubtitle(entry),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              fluent.IconButton(
                                icon: Icon(
                                  entry['favorite'] == true
                                      ? fluent.FluentIcons.favorite_star_fill
                                      : fluent.FluentIcons.favorite_star,
                                  color: entry['favorite'] == true
                                      ? accent
                                      : Colors.white54,
                                ),
                                onPressed: () {
                                  widget.service.toggleFavorite(id);
                                  setState(() {});
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _windowsMetric(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF1B1D1A),
      border: Border.all(color: Colors.white12),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        Icon(icon, color: accent, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: Colors.white54),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _vault() => CustomScrollView(
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 100),
        sliver: SliverList.list(
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.key_rounded,
                    color: Color(0xFF17200F),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '2Password',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                IconButton(
                  tooltip: 'Notifications',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          NotificationsPage(service: widget.service),
                    ),
                  ),
                  icon: const Icon(Icons.notifications_none_rounded),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Material(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TrashPage(service: widget.service),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.delete_outline_rounded, color: accent),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Trash',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Restore or permanently delete items',
                              style: TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        widget.service.deletedEntries.length.toString(),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right, color: Colors.grey),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_selectionMode) _selectionToolbar(),
            _recentNotifications(),
            const SizedBox(height: 18),
            const Text(
              'YOUR PRIVATE SPACE',
              style: TextStyle(
                color: Colors.grey,
                fontSize: 11,
                letterSpacing: 1.8,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Everything,\nunder control.',
              style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                fontWeight: FontWeight.w800,
                height: 1.04,
                letterSpacing: -1.4,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _stat(
                    'SAVED ITEMS',
                    widget.service.entries.length.toString(),
                    Icons.inventory_2_outlined,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _stat(
                    'FAVORITES',
                    widget.service.entries
                        .where((e) => e['favorite'] == true)
                        .length
                        .toString(),
                    Icons.star_outline,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            TextField(
              onChanged: (v) => setState(() => query = v),
              decoration: const InputDecoration(
                hintText: 'Search your vault',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  'Your vault',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const Spacer(),
                Text(
                  visible.length.toString() + ' ITEMS',
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 10,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: ChoiceChip(
                label: const Text('Favorites'),
                selected: favorites,
                onSelected: (v) => setState(() => favorites = v),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final category in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(category),
                        selected: selectedCategory == category,
                        onSelected: (_) =>
                            setState(() => selectedCategory = category),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (visible.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.shield_outlined, size: 42, color: Colors.grey),
                      SizedBox(height: 12),
                      Text('Your vault is empty'),
                      SizedBox(height: 5),
                      Text(
                        'Add your first item to get started.',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            for (final e in visible)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _tile(e),
              ),
          ],
        ),
      ),
    ],
  );

  Widget _selectionToolbar() => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: BoxDecoration(
      color: accent.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: accent.withValues(alpha: .25)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            '${_selectedEntryIds.length} selected',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          tooltip: 'Select all visible',
          onPressed: _selectAllVisible,
          icon: const Icon(Icons.select_all_rounded),
        ),
        IconButton(
          tooltip: 'Add to Favorites',
          onPressed: () => _setSelectedFavorites(true),
          icon: const Icon(Icons.star_outline_rounded),
        ),
        IconButton(
          tooltip: 'Remove from Favorites',
          onPressed: () => _setSelectedFavorites(false),
          icon: const Icon(Icons.star_rounded),
        ),
        IconButton(
          tooltip: 'Move selected to Trash',
          onPressed: _deleteSelectedEntries,
          icon: const Icon(
            Icons.delete_outline_rounded,
            color: Colors.redAccent,
          ),
        ),
        IconButton(
          tooltip: 'Clear selection',
          onPressed: () => setState(_selectedEntryIds.clear),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    ),
  );

  Widget _recentNotifications() {
    final recent = widget.service.recentPasswordNotifications.take(3).toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.notifications_active_outlined,
                color: accent,
                size: 19,
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'Recent notifications',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => NotificationsPage(service: widget.service),
                  ),
                ),
                child: const Text('View all'),
              ),
            ],
          ),
          if (recent.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No recent security alerts.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            )
          else
            for (final alert in recent)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  alert['kind'] == 'Common password'
                      ? Icons.error_outline
                      : Icons.warning_amber_rounded,
                  color: alert['kind'] == 'Common password'
                      ? Colors.redAccent
                      : Colors.orangeAccent,
                ),
                title: Text(
                  alert['title'] ?? 'Password alert',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(alert['kind'] ?? 'Security alert'),
              ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, IconData icon) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: accent, size: 18),
        const SizedBox(height: 13),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 9,
            letterSpacing: 1.2,
            color: Colors.grey,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );

  Widget _tile(Map<String, dynamic> e) {
    final id = e['id'] as String;
    final selected = _selectedEntryIds.contains(id);
    return Material(
      color: selected
          ? accent.withValues(alpha: .10)
          : Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onLongPress: () => _toggleEntrySelection(id),
        onTap: () => _selectionMode ? _toggleEntrySelection(id) : _details(e),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  selected
                      ? Icons.check_rounded
                      : _itemIcon(e['type']?.toString() ?? 'login'),
                  color: accent,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e['title'].toString(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _itemSubtitle(e),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: e['favorite'] == true
                    ? 'Remove favorite'
                    : 'Add favorite',
                onPressed: () =>
                    widget.service.toggleFavorite(e['id'] as String),
                icon: Icon(
                  e['favorite'] == true
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  color: e['favorite'] == true ? accent : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _itemIcon(String type) => switch (type) {
    'secureNote' => Icons.note_alt_outlined,
    'identity' => Icons.badge_outlined,
    'paymentCard' => Icons.credit_card_outlined,
    _ => Icons.key_rounded,
  };

  String _itemSubtitle(Map<String, dynamic> item) {
    final fields = Map<String, dynamic>.from(
      (item['fields'] as Map?) ?? const {},
    );
    switch (item['type']) {
      case 'secureNote':
        return 'Secure note';
      case 'identity':
        return (fields['email'] ?? fields['phone'] ?? 'Identity').toString();
      case 'paymentCard':
        final number = (fields['cardNumber'] ?? '').toString().replaceAll(
          RegExp(r'\s'),
          '',
        );
        return number.isEmpty
            ? 'Payment card'
            : '•••• ${number.substring(number.length > 4 ? number.length - 4 : 0)}';
      default:
        return item['username']?.toString() ?? '';
    }
  }

  Future<void> _add() async {
    final type = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Add to your vault',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 12),
              _itemTypeChoice(
                sheet,
                'login',
                'Login',
                'Passwords and sign-in details',
                Icons.key_outlined,
              ),
              _itemTypeChoice(
                sheet,
                'secureNote',
                'Secure note',
                'Private text and sensitive notes',
                Icons.note_alt_outlined,
              ),
              _itemTypeChoice(
                sheet,
                'identity',
                'Identity',
                'Personal and contact information',
                Icons.badge_outlined,
              ),
              _itemTypeChoice(
                sheet,
                'paymentCard',
                'Payment card',
                'Card details stored encrypted',
                Icons.credit_card_outlined,
              ),
              const Divider(),
              if (PlatformProfile.of(context).supportsCameraQr)
                ListTile(
                  leading: const Icon(Icons.qr_code_scanner, color: accent),
                  title: const Text('Scan authenticator code'),
                  subtitle: const Text('Add a TOTP code from a QR code'),
                  onTap: () => Navigator.pop(sheet, 'scanAuthenticator'),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || type == null) return;
    if (type == 'scanAuthenticator') {
      await _scanAuthenticator();
    } else {
      await _editEntry(type: type);
    }
  }

  Future<void> _scanAuthenticator() async {
    final result = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const _OtpScanner()));
    if (result == null || !mounted) return;
    try {
      final parsed = TotpService.parseUri(result);
      await widget.service.addAuthenticatorCode(
        issuer: parsed.issuer,
        account: parsed.account,
        secret: parsed.secret,
        digits: parsed.digits,
        period: parsed.period,
      );
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Authenticator code added securely.')),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This QR code is not a supported authenticator code.',
            ),
          ),
        );
    }
  }

  Widget _itemTypeChoice(
    BuildContext sheet,
    String type,
    String title,
    String subtitle,
    IconData icon,
  ) => ListTile(
    leading: Icon(icon, color: accent),
    title: Text(title),
    subtitle: Text(subtitle),
    onTap: () => Navigator.pop(sheet, type),
  );

  Future<void> _editEntry({Map<String, dynamic>? entry, String? type}) async {
    final itemType = entry?['type']?.toString() ?? type ?? 'login';
    final existing = Map<String, dynamic>.from(
      (entry?['fields'] as Map?) ?? const {},
    );
    final title = TextEditingController(
      text: entry?['title']?.toString() ?? '',
    );
    final category = TextEditingController(
      text: entry?['category']?.toString() ?? 'Uncategorized',
    );
    final specs = <String, List<List<Object>>>{
      'login': [
        ['Username / email', 'username', false],
        ['Password', 'password', true],
        ['Website', 'website', false],
        ['Android app package', 'appPackage', false],
        ['Notes', 'notes', false],
      ],
      'secureNote': [
        ['Note', 'note', false],
      ],
      'identity': [
        ['Full name', 'fullName', false],
        ['Email', 'email', false],
        ['Phone', 'phone', false],
        ['Address', 'address', false],
        ['Date of birth', 'dateOfBirth', false],
        ['Notes', 'notes', false],
      ],
      'paymentCard': [
        ['Cardholder name', 'cardholder', false],
        ['Card number', 'cardNumber', true],
        ['Expiry (MM/YY)', 'expiry', false],
        ['Security code', 'securityCode', true],
        ['Billing address', 'billingAddress', false],
        ['Notes', 'notes', false],
      ],
    }[itemType]!;
    final controllers = <String, TextEditingController>{};
    for (final spec in specs) {
      final field = spec[1] as String;
      controllers[field] = TextEditingController(
        text: itemType == 'login'
            ? (entry?[field]?.toString() ?? existing[field]?.toString() ?? '')
            : (existing[field]?.toString() ?? ''),
      );
    }
    final name = switch (itemType) {
      'secureNote' => 'Secure note',
      'identity' => 'Identity',
      'paymentCard' => 'Payment card',
      _ => 'Login',
    };
    final form = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        title: Text(entry == null ? 'New $name' : 'Edit $name'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Enter a name' : null,
              ),
              const SizedBox(height: 10),
              for (final spec in specs) ...[
                TextFormField(
                  controller: controllers[spec[1] as String],
                  obscureText: spec[2] as bool,
                  autocorrect: !(spec[2] as bool),
                  enableSuggestions: !(spec[2] as bool),
                  maxLines:
                      const [
                        'note',
                        'notes',
                        'address',
                        'billingAddress',
                      ].contains(spec[1])
                      ? 3
                      : 1,
                  keyboardType: spec[1] == 'email'
                      ? TextInputType.emailAddress
                      : spec[1] == 'website'
                      ? TextInputType.url
                      : const [
                          'phone',
                          'cardNumber',
                          'securityCode',
                        ].contains(spec[1])
                      ? TextInputType.number
                      : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: spec[0] as String,
                    hintText: spec[1] == 'website'
                        ? 'https://example.com'
                        : spec[1] == 'appPackage'
                        ? 'com.example.app'
                        : null,
                  ),
                ),
                if (itemType == 'login' && spec[1] == 'password')
                  AnimatedBuilder(
                    animation: controllers['password']!,
                    builder: (context, _) => Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: PasswordStrengthIndicator(
                        password: controllers['password']!.text,
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: category,
                decoration: const InputDecoration(
                  labelText: 'Folder / category',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!form.currentState!.validate()) return;
              final values = <String, String>{
                for (final spec in specs)
                  spec[1] as String: controllers[spec[1] as String]!.text,
              };
              try {
                if (entry == null) {
                  await widget.service.addEntry(
                    title: title.text.trim(),
                    username: values['username'] ?? '',
                    password: values['password'] ?? '',
                    notes: values['notes'] ?? values['note'] ?? '',
                    category: category.text.trim(),
                    type: itemType,
                    fields: values,
                  );
                } else {
                  await widget.service.updateEntry(
                    id: entry['id'] as String,
                    title: title.text.trim(),
                    username: values['username'] ?? '',
                    password: values['password'] ?? '',
                    notes: values['notes'] ?? values['note'] ?? '',
                    category: category.text.trim(),
                    type: itemType,
                    fields: values,
                  );
                }
                if (dialog.mounted) Navigator.pop(dialog);
              } catch (_) {
                if (dialog.mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not save this vault item.'),
                    ),
                  );
              }
            },
            child: const Text('Save securely'),
          ),
        ],
      ),
    );
    title.dispose();
    category.dispose();
    for (final controller in controllers.values) {
      controller.dispose();
    }
  }

  void _details(Map<String, dynamic> e) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (d) => _Details(
      entry: e,
      onEdit: () async {
        Navigator.pop(d);
        await _editEntry(entry: e);
      },
      onDelete: () async {
        await widget.service.deleteEntry(e['id'] as String);
        if (d.mounted) Navigator.pop(d);
      },
    ),
  );

  Widget _authenticator() => AuthenticatorPanel(service: widget.service);

  Widget _settings() => ListView(
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 100),
    children: [
      Text(
        'Settings',
        style: Theme.of(
          context,
        ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      const Text(
        'Security, vault, and app preferences',
        style: TextStyle(color: Colors.grey),
      ),
      const SizedBox(height: 18),
      _settingsGroup('SECURITY', Icons.shield_outlined, [
        _settingsSubgroup('Session & privacy', Icons.timer_outlined, [
          _timeoutSettingsTile(),
          const ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12),
            leading: Icon(Icons.content_paste_off_outlined),
            title: Text('Clipboard clearing'),
            subtitle: Text(
              'Copied passwords clear after 30 seconds when supported',
            ),
          ),
        ]),
        _settingsSubgroup('Authentication', Icons.fingerprint, [
          _biometricSettingsTile(),
          _autofillSettingsTile(),
          _iosAutofillSettingsTile(),
          _autofillSaveSettingsTile(),
          const ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12),
            leading: Icon(Icons.key_outlined),
            title: Text('Passkeys'),
            subtitle: Text(
              'Coming soon · Passkey creation, system autofill, and secure credential migration are not available in this build.',
            ),
          ),
        ]),
      ]),
      _settingsGroup('VAULT', Icons.lock_outline, [
        ListTile(
          leading: const Icon(Icons.delete_outline),
          title: const Text('Trash and deleted items'),
          subtitle: Text(
            '${widget.service.deletedEntries.length} deleted items',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => TrashPage(service: widget.service),
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.notifications_none_rounded),
          title: const Text('Notifications'),
          subtitle: const Text('Updates and security alerts'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => NotificationsPage(service: widget.service),
            ),
          ),
        ),
        _settingsSubgroup(
          'Encryption & storage',
          Icons.enhanced_encryption_outlined,
          const [
            ListTile(
              contentPadding: EdgeInsets.symmetric(horizontal: 12),
              leading: Icon(Icons.enhanced_encryption_outlined),
              title: Text('Encryption'),
              subtitle: Text('Argon2id + AES-256-GCM'),
            ),
            ListTile(
              contentPadding: EdgeInsets.symmetric(horizontal: 12),
              leading: Icon(Icons.phone_android_rounded),
              title: Text('Storage'),
              subtitle: Text('Encrypted on this device · No cloud account'),
            ),
          ],
        ),
        _settingsSubgroup('Backup & recovery', Icons.backup_outlined, [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: const Icon(Icons.cloud_outlined),
            title: const Text('Cloud backup'),
            subtitle: const Text(
              'Coming soon · Encrypted sync and backup providers are not connected yet.',
            ),
            trailing: const Text(
              'Coming soon',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: const Icon(Icons.import_export_rounded),
            title: const Text('Import & export'),
            subtitle: const Text('CSV, JSON, and ZIP portable formats'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => DataTransferPage(service: widget.service),
              ),
            ),
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: const Icon(Icons.backup_outlined),
            title: const Text('Encrypted backup'),
            subtitle: const Text('Create or restore a protected vault backup'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BackupRecoveryPage(service: widget.service),
              ),
            ),
          ),
        ]),
      ]),
      _settingsGroup('APP', Icons.tune_rounded, [
        _settingsSubgroup('Updates & about', Icons.system_update_alt, const [
          _AppUpdateTile(),
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12),
            leading: Icon(Icons.info_outline),
            title: Text('About 2Password'),
            subtitle: Text('Version 0.1.5 · Early access'),
          ),
        ]),
      ]),
      const SizedBox(height: 14),
      FilledButton.tonalIcon(
        onPressed: widget.service.lock,
        icon: const Icon(Icons.lock_outline),
        label: const Text('Lock vault'),
      ),
      const SizedBox(height: 14),
      const Text(
        'Keep your master password safe. Recovery requires your encrypted backup and its separate password.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: Colors.grey),
      ),
    ],
  );

  Widget _settingsGroup(String title, IconData icon, List<Widget> children) =>
      Card(
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: title == 'SECURITY',
            leading: Icon(icon, color: accent),
            title: Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3,
              ),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            children: children,
          ),
        ),
      );

  Widget _settingsSubgroup(
    String title,
    IconData icon,
    List<Widget> children,
  ) => Padding(
    padding: const EdgeInsets.only(left: 8, right: 8, bottom: 4),
    child: ExpansionTile(
      leading: Icon(icon, size: 19),
      title: Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      childrenPadding: const EdgeInsets.only(left: 8, right: 8, bottom: 6),
      children: children,
    ),
  );

  Widget _timeoutSettingsTile() => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    leading: const Icon(Icons.timer_outlined),
    title: const Text('Auto-lock timeout'),
    subtitle: const Text(
      'Lock after inactivity or when returning from background',
    ),
    trailing: DropdownButton<int>(
      value: _appIdleTimeout(context),
      underline: const SizedBox.shrink(),
      items: const [1, 5, 10, 15, 30, 60]
          .map(
            (v) => DropdownMenuItem(
              value: v,
              child: Text(v == 60 ? '1 hour' : '$v min'),
            ),
          )
          .toList(),
      onChanged: (value) async {
        if (value == null) return;
        try {
          await widget.service.setIdleTimeoutMinutes(value);
          context.findAncestorStateOfType<_AppState>()?._updateIdleTimeout(
            value,
          );
        } catch (_) {
          if (mounted)
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Could not save auto-lock timeout.'),
              ),
            );
        }
      },
    ),
  );

  int _appIdleTimeout(BuildContext context) =>
      context.findAncestorStateOfType<_AppState>()?._idleTimeoutMinutes ?? 5;

  Widget _biometricSettingsTile() =>
      !PlatformProfile.of(context).supportsBiometrics
      ? const SizedBox.shrink()
      : FutureBuilder<bool>(
          future: widget.service.biometricUnlockEnabled,
          builder: (context, snapshot) => ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: const Icon(Icons.fingerprint),
            title: const Text('Biometric unlock'),
            subtitle: Text(
              snapshot.data == true
                  ? 'Enabled · Protected by device secure storage'
                  : 'Use fingerprint or device authentication',
            ),
            trailing: snapshot.connectionState == ConnectionState.waiting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : TextButton(
                    onPressed: () async {
                      try {
                        if (snapshot.data == true) {
                          await widget.service.disableBiometricUnlock();
                        } else {
                          await widget.service.enableBiometricUnlock();
                        }
                        if (mounted) setState(() {});
                      } catch (_) {
                        if (mounted)
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Biometric setup failed. Check your device lock and biometrics.',
                              ),
                            ),
                          );
                      }
                    },
                    child: Text(snapshot.data == true ? 'Disable' : 'Enable'),
                  ),
          ),
        );

  Widget _autofillSaveSettingsTile() =>
      PlatformProfile.currentPlatform != AppPlatform.android
      ? const SizedBox.shrink()
      : FutureBuilder<AutofillPreferences>(
          future: AutofillService().preferences,
          builder: (context, snapshot) => SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            secondary: const Icon(Icons.save_outlined),
            title: const Text('Offer to save new logins'),
            subtitle: const Text(
              'Show an in-app review when Android detects a new login.',
            ),
            value: snapshot.data?.enableSaving ?? true,
            onChanged: snapshot.hasData
                ? (enabled) async {
                    try {
                      await AutofillService().setPreferences(
                        snapshot.data!.copyWith(enableSaving: enabled),
                      );
                      if (mounted) setState(() {});
                    } catch (_) {
                      if (mounted)
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Could not update the Autofill save preference.',
                            ),
                          ),
                        );
                    }
                  }
                : null,
          ),
        );

  Widget _iosAutofillSettingsTile() =>
      PlatformProfile.currentPlatform != AppPlatform.ios
      ? const SizedBox.shrink()
      : const ListTile(
          contentPadding: EdgeInsets.symmetric(horizontal: 12),
          leading: Icon(Icons.password_rounded),
          title: Text('2Password'),
          subtitle: Text(
            'iOS Password AutoFill is coming soon. It requires a native credential extension.',
          ),
          trailing: Text(
            'Coming soon',
            style: TextStyle(color: Colors.white54),
          ),
        );

  Widget _autofillSettingsTile() =>
      PlatformProfile.currentPlatform != AppPlatform.android
      ? const SizedBox.shrink()
      : FutureBuilder<AutofillServiceStatus>(
          future: AutofillService().status,
          builder: (context, snapshot) => ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            leading: const Icon(Icons.password_rounded),
            title: const Text('2Password'),
            subtitle: Text(
              snapshot.data == AutofillServiceStatus.enabled
                  ? 'Enabled. In Chrome 135+, also choose 2Password under Settings → Autofill services.'
                  : 'Choose 2Password as your Android autofill provider. Browser support depends on the browser.',
            ),
            trailing: TextButton(
              onPressed: () async {
                try {
                  await AutofillService().requestSetAutofillService();
                } catch (_) {
                  if (mounted)
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Could not open Android Autofill settings.',
                        ),
                      ),
                    );
                }
              },
              child: const Text('Open'),
            ),
          ),
        );
}

class BackupRecoveryPage extends StatefulWidget {
  const BackupRecoveryPage({required this.service, super.key});
  final VaultService service;

  @override
  State<BackupRecoveryPage> createState() => _BackupRecoveryPageState();
}

class _BackupRecoveryPageState extends State<BackupRecoveryPage> {
  bool _busy = false;

  Future<String?> _askPassword({required bool confirm}) async {
    final password = TextEditingController();
    final repeated = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(confirm ? 'Create encrypted backup' : 'Restore backup'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: password,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(labelText: 'Backup password'),
            ),
            if (confirm) ...[
              const SizedBox(height: 10),
              TextField(
                controller: repeated,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Confirm backup password',
                ),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              'Use at least 12 characters. This password is separate from your master password.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (password.text.length < 12 ||
                  (confirm && password.text != repeated.text))
                return;
              Navigator.pop(dialogContext, password.text);
            },
            child: Text(confirm ? 'Create backup' : 'Unlock backup'),
          ),
        ],
      ),
    );
    password.dispose();
    repeated.dispose();
    return result;
  }

  Future<void> _createBackup() async {
    final password = await _askPassword(confirm: true);
    if (password == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final backup = await widget.service.exportEncryptedBackup(password);
      final path = await FilePicker.saveFile(
        dialogTitle: 'Save encrypted 2Password backup',
        fileName: '2Password-backup.2pvault',
        darwinOptions: const DarwinOptions(saveExtensions: ['2pvault']),
        windowsOptions: const WindowsOptions(saveExtensions: ['2pvault']),
        linuxOptions: const LinuxOptions(saveExtensions: ['2pvault']),
        bytes: Uint8List.fromList(utf8.encode(backup)),
      );
      if (mounted && path != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Encrypted backup saved. Keep the backup password safe.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not create or save the encrypted backup.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['2pvault'],
    );
    if (picked == null || !mounted) return;
    final bytes = await _readPickedFileBytes(picked);
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not read the selected backup file.'),
        ),
      );
      return;
    }
    final password = await _askPassword(confirm: false);
    if (password == null || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Replace vault contents?'),
        content: const Text(
          'The current logins and authenticator records will be replaced by the backup contents. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Replace vault'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.restoreEncryptedBackup(utf8.decode(bytes), password);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vault restored from encrypted backup.'),
          ),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Restore failed. Check the backup file and password; your current vault was kept.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Backup & recovery')),
    body: ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const Icon(Icons.shield_outlined, size: 42, color: accent),
        const SizedBox(height: 14),
        Text(
          'Keep a recovery copy',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'Backups include saved logins and authenticator codes. They are encrypted with a separate password before being written to a file.',
        ),
        const SizedBox(height: 18),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.lock_outline),
          title: const Text('Create encrypted backup'),
          subtitle: const Text('Export a password-protected .2pvault file'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _busy ? null : _createBackup,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.restore),
          title: const Text('Restore backup'),
          subtitle: const Text(
            'Replace this unlocked vault from a backup file',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: _busy ? null : _restoreBackup,
        ),
        if (_busy) const LinearProgressIndicator(),
        const SizedBox(height: 18),
        const Text('Recovery', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text(
          'If you forget your master password, choose “Recover from encrypted backup” on the unlock screen. You will need the backup file and its separate backup password, then you can set a new master password.',
          style: TextStyle(color: Colors.grey, height: 1.45),
        ),
        const SizedBox(height: 14),
        const Text(
          'Important: Keep at least one backup outside this phone. 2Password cannot recover a lost backup password.',
          style: TextStyle(color: Colors.orange, fontSize: 12, height: 1.45),
        ),
      ],
    ),
  );
}

class _AppUpdateTile extends StatefulWidget {
  const _AppUpdateTile();
  @override
  State<_AppUpdateTile> createState() => _AppUpdateTileState();
}

class _AppUpdateTileState extends State<_AppUpdateTile> {
  final _updates = AppUpdateService();
  AppRelease? _release;
  bool _checking = false;
  bool _installing = false;
  String? _error;

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final result = await _updates.check();
      if (mounted) setState(() => _release = result);
    } catch (_) {
      if (mounted)
        setState(
          () => _error =
              'Could not check GitHub releases. Check your internet connection.',
        );
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _install() async {
    final release = _release;
    if (release == null) return;
    setState(() {
      _installing = true;
      _error = null;
    });
    try {
      await _updates.downloadAndInstall(release);
    } catch (_) {
      if (mounted)
        setState(
          () => _error =
              'Update could not be installed. Allow this app to install unknown apps, then try again.',
        );
    } finally {
      if (mounted) setState(() => _installing = false);
    }
  }

  @override
  void dispose() {
    _updates.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canInstallApk =
        PlatformProfile.currentPlatform == AppPlatform.android;
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.system_update_alt),
          title: const Text('App updates'),
          subtitle: Text(
            _error ??
                (_release == null
                    ? 'Check GitHub for the latest version'
                    : _release!.hasUpdate
                    ? canInstallApk
                          ? 'Version ${_release!.version} is available'
                          : 'Version ${_release!.version} is available on GitHub Releases'
                    : 'You are using the latest version'),
          ),
          trailing: _checking
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : _release?.hasUpdate == true && canInstallApk
              ? TextButton(
                  onPressed: _installing ? null : _install,
                  child: Text(_installing ? 'Installing…' : 'Download'),
                )
              : TextButton(onPressed: _check, child: const Text('Check')),
        ),
        if (_installing) const LinearProgressIndicator(),
      ],
    );
  }
}

class _Details extends StatefulWidget {
  const _Details({
    required this.entry,
    required this.onDelete,
    required this.onEdit,
  });
  final Map<String, dynamic> entry;
  final VoidCallback onDelete;
  final VoidCallback onEdit;
  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  bool reveal = false;
  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final type = e['type']?.toString() ?? 'login';
    final fields = Map<String, dynamic>.from((e['fields'] as Map?) ?? const {});
    final labels = <String, String>{
      'username': 'USERNAME',
      'password': 'PASSWORD',
      'website': 'WEBSITE',
      'appPackage': 'ANDROID APP',
      'notes': 'NOTES',
      'fullName': 'FULL NAME',
      'email': 'EMAIL',
      'phone': 'PHONE',
      'address': 'ADDRESS',
      'dateOfBirth': 'DATE OF BIRTH',
      'cardholder': 'CARDHOLDER',
      'cardNumber': 'CARD NUMBER',
      'expiry': 'EXPIRY',
      'securityCode': 'SECURITY CODE',
      'billingAddress': 'BILLING ADDRESS',
      'note': 'NOTE',
    };
    final values = <String, dynamic>{};
    if (type == 'login') {
      values.addAll({
        'username': e['username'],
        'password': e['password'],
        'website': fields['website'] ?? e['website'],
        'appPackage': fields['appPackage'],
        'notes': e['notes'],
      });
    } else {
      values.addAll(fields);
    }
    final protectedFields = {'password', 'cardNumber', 'securityCode'};
    final history =
        (e['passwordHistory'] as List?)
            ?.whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList() ??
        const <Map<String, dynamic>>[];
    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        10,
        22,
        MediaQuery.of(context).viewInsets.bottom + 28,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              e['title'].toString(),
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              (e['category'] ?? 'Uncategorized').toString(),
              style: const TextStyle(color: accent),
            ),
            const SizedBox(height: 20),
            for (final field in values.entries.where(
              (field) => (field.value?.toString() ?? '').isNotEmpty,
            )) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _value(
                      labels[field.key] ?? field.key.toUpperCase(),
                      protectedFields.contains(field.key) && !reveal
                          ? '••••••••••••'
                          : field.value.toString(),
                    ),
                  ),
                  if (protectedFields.contains(field.key))
                    IconButton(
                      tooltip: reveal ? 'Hide secret' : 'Reveal secret',
                      onPressed: () => setState(() => reveal = !reveal),
                      icon: Icon(
                        reveal ? Icons.visibility_off : Icons.visibility,
                      ),
                    ),
                  if (protectedFields.contains(field.key))
                    IconButton(
                      tooltip: 'Copy secret',
                      onPressed: () =>
                          copySensitiveText(context, field.value.toString()),
                      icon: const Icon(Icons.copy),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (type == 'login' && history.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    builder: (_) => _PasswordHistorySheet(history: history),
                  ),
                  icon: const Icon(Icons.history_rounded),
                  label: Text('Password history (${history.length})'),
                ),
              ),
            const SizedBox(height: 14),
            Row(
              children: [
                TextButton.icon(
                  onPressed: widget.onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: widget.onDelete,
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.redAccent,
                  ),
                  label: const Text(
                    'Delete',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _value(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          letterSpacing: 1.3,
          color: Colors.grey,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 7),
      SelectableText(
        value,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ],
  );
}

class _PasswordHistorySheet extends StatefulWidget {
  const _PasswordHistorySheet({required this.history});
  final List<Map<String, dynamic>> history;

  @override
  State<_PasswordHistorySheet> createState() => _PasswordHistorySheetState();
}

class _PasswordHistorySheetState extends State<_PasswordHistorySheet> {
  final Set<int> _revealed = {};

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Password history',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            const Text(
              'Previous passwords are stored inside your encrypted vault. The latest 10 changes are kept.',
            ),
            const SizedBox(height: 12),
            for (var index = 0; index < widget.history.length; index++) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: SelectableText(
                  _revealed.contains(index)
                      ? widget.history[index]['password']?.toString() ?? ''
                      : '••••••••••••',
                ),
                subtitle: Text(() {
                  final raw = widget.history[index]['changedAt']?.toString();
                  final date = raw == null ? null : DateTime.tryParse(raw);
                  return date == null
                      ? 'Previous password'
                      : 'Changed ${date.toLocal()}';
                }()),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: _revealed.contains(index)
                          ? 'Hide password'
                          : 'Reveal password',
                      onPressed: () => setState(() {
                        if (!_revealed.add(index)) _revealed.remove(index);
                      }),
                      icon: Icon(
                        _revealed.contains(index)
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy previous password',
                      onPressed: () => copySensitiveText(
                        context,
                        widget.history[index]['password']?.toString() ?? '',
                      ),
                      icon: const Icon(Icons.copy),
                    ),
                  ],
                ),
              ),
              if (index + 1 < widget.history.length) const Divider(height: 1),
            ],
          ],
        ),
      ),
    ),
  );
}

class PasswordStrengthIndicator extends StatelessWidget {
  const PasswordStrengthIndicator({required this.password, super.key});
  final String password;

  @override
  Widget build(BuildContext context) {
    final result = assessPasswordStrength(password);
    final color = result.score <= 1
        ? Colors.redAccent
        : result.score == 2
        ? Colors.orangeAccent
        : accent;
    return Semantics(
      label: 'Password strength: ${result.label}. ${result.advice}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Strength estimate',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              Text(
                result.label,
                style: TextStyle(
                  fontSize: 12,
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          LinearProgressIndicator(
            value: result.score / 4,
            minHeight: 5,
            backgroundColor: Colors.white12,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
          const SizedBox(height: 5),
          Text(
            result.advice,
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

class TrashPage extends StatefulWidget {
  const TrashPage({required this.service, super.key});
  final VaultService service;
  @override
  State<TrashPage> createState() => _TrashPageState();
}

class _TrashPageState extends State<TrashPage> {
  Future<void> _empty() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Empty trash?'),
        content: const Text(
          'Items will be permanently deleted from this encrypted vault.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (yes == true) await widget.service.emptyTrash();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.service,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: const Text('Trash'),
        actions: [
          if (widget.service.deletedEntries.isNotEmpty)
            IconButton(
              tooltip: 'Empty trash',
              onPressed: _empty,
              icon: const Icon(Icons.delete_forever_outlined),
            ),
        ],
      ),
      body: widget.service.deletedEntries.isEmpty
          ? const Center(child: Text('Trash is empty'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Deleted items remain encrypted until restored or permanently deleted.',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 12),
                for (final e in widget.service.deletedEntries)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.delete_outline),
                      title: Text(e['title']?.toString() ?? 'Deleted item'),
                      subtitle: Text(e['deletedAt']?.toString() ?? 'Deleted'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'restore')
                            await widget.service.restoreEntry(
                              e['id'] as String,
                            );
                          if (v == 'delete')
                            await widget.service.permanentlyDeleteEntry(
                              e['id'] as String,
                            );
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'restore',
                            child: Text('Restore'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete permanently'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    ),
  );
}

class PasswordMonitorPage extends StatefulWidget {
  const PasswordMonitorPage({required this.service, super.key});
  final VaultService service;
  @override
  State<PasswordMonitorPage> createState() => _PasswordMonitorPageState();
}

class _PasswordMonitorPageState extends State<PasswordMonitorPage> {
  List<Map<String, String>> findings = [];
  bool scanned = false;
  void _scan() {
    setState(() {
      findings = widget.service.scanPasswordMonitor();
      scanned = true;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Password Monitor')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Your password health',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'Scan your encrypted vault for reused, short, and commonly weak passwords. All checks run on this device; passwords are never uploaded.',
          style: TextStyle(color: Colors.grey, height: 1.45),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _scan,
            icon: const Icon(Icons.radar_rounded),
            label: const Text('Scan passwords'),
          ),
        ),
        const SizedBox(height: 18),
        if (!scanned)
          const ListTile(
            leading: Icon(Icons.shield_outlined),
            title: Text('Scan when you are ready'),
            subtitle: Text(
              'Your vault will not be checked until you tap Scan passwords.',
            ),
          ),
        if (scanned && findings.isEmpty)
          const ListTile(
            leading: Icon(Icons.verified_user_outlined, color: accent),
            title: Text('No local issues found'),
            subtitle: Text(
              'No duplicate, short, or common weak passwords were detected.',
            ),
          ),
        if (scanned && findings.isNotEmpty) ...[
          Text(
            '${findings.length} findings',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          for (final f in findings)
            Card(
              child: ListTile(
                leading: Icon(
                  f['kind'] == 'Common password'
                      ? Icons.error_outline_rounded
                      : Icons.warning_amber_rounded,
                  color: f['kind'] == 'Common password'
                      ? Colors.redAccent
                      : Colors.orangeAccent,
                ),
                title: Text(f['title']!),
                subtitle: Text('${f['kind']} · ${f['detail']}'),
              ),
            ),
        ],
        const SizedBox(height: 12),
        const Text(
          'This local scan does not query breach databases, so it cannot confirm whether a password appeared in a known data breach.',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
      ],
    ),
  );
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({required this.service, super.key});
  final VaultService service;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool checkingUpdate = false;
  String? updateMessage;
  bool? updateAvailable;
  List<Map<String, String>> findings = [];
  @override
  void initState() {
    super.initState();
    findings = widget.service.recentPasswordNotifications;
  }

  void _refreshSecurity() {
    setState(() => findings = widget.service.scanPasswordMonitor());
  }

  Future<void> _checkUpdates() async {
    setState(() {
      checkingUpdate = true;
      updateMessage = null;
    });
    final updater = AppUpdateService();
    try {
      final release = await updater.check();
      if (!mounted) return;
      setState(() {
        updateAvailable = release.hasUpdate;
        updateMessage = release.hasUpdate
            ? PlatformProfile.currentPlatform == AppPlatform.android
                  ? '2Password v${release.version} is available.'
                  : 'Android v${release.version} is available; this platform build is not published yet.'
            : 'You are using the latest release.';
      });
      if (release.hasUpdate && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(updateMessage!)));
      }
    } catch (_) {
      if (mounted)
        setState(() {
          updateAvailable = null;
          updateMessage =
              'Could not check GitHub Releases. Connect to the internet and try again.';
        });
    } finally {
      updater.dispose();
      if (mounted) setState(() => checkingUpdate = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        IconButton(
          tooltip: 'Refresh security alerts',
          onPressed: _refreshSecurity,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Security alerts',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (findings.isEmpty)
          const ListTile(
            leading: Icon(Icons.verified_user_outlined, color: accent),
            title: Text('No password warnings'),
            subtitle: Text(
              'Run a scan in Password Monitor to review your vault.',
            ),
          ),
        for (final f in findings)
          Card(
            child: ListTile(
              leading: Icon(
                f['kind'] == 'Common password'
                    ? Icons.error_outline
                    : Icons.warning_amber_rounded,
                color: f['kind'] == 'Common password'
                    ? Colors.redAccent
                    : Colors.orangeAccent,
              ),
              title: Text(f['title']!),
              subtitle: Text('${f['kind']} · ${f['detail']}'),
            ),
          ),
        const Divider(height: 30),
        Text(
          'App updates',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        ListTile(
          leading: const Icon(Icons.system_update_alt),
          title: const Text('Check for updates'),
          subtitle: Text(
            updateMessage ?? 'Check the latest published GitHub release.',
          ),
          trailing: checkingUpdate
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  updateAvailable == true ? Icons.download_done : Icons.refresh,
                ),
          onTap: checkingUpdate ? null : _checkUpdates,
        ),
        const SizedBox(height: 8),
        const Text(
          'Security alerts are generated locally while the vault is unlocked. Update checks contact GitHub only when you request them. This is an in-app notification centre, not Android push notifications.',
          style: TextStyle(color: Colors.grey, fontSize: 12, height: 1.45),
        ),
      ],
    ),
  );
}

class AuthenticatorPanel extends StatefulWidget {
  const AuthenticatorPanel({required this.service, super.key});
  final VaultService service;

  @override
  State<AuthenticatorPanel> createState() => _AuthenticatorPanelState();
}

class _AuthenticatorPanelState extends State<AuthenticatorPanel> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = widget.service.authenticatorCodes;
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Text(
          'Authenticator',
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'Time-based one-time codes stored separately from login entries.',
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            if (PlatformProfile.of(context).supportsCameraQr) ...[
              Expanded(
                child: FilledButton.icon(
                  onPressed: _scan,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('Scan QR code'),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _manual,
                icon: const Icon(Icons.add),
                label: const Text('Add manually'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        if (accounts.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 44),
            child: Column(
              children: [
                Icon(Icons.shield_moon_outlined, size: 44, color: Colors.grey),
                SizedBox(height: 12),
                Text('No authenticator codes yet'),
                SizedBox(height: 6),
                Text(
                  'Scan an authenticator QR code or add a secret manually.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
        for (final entry in accounts) _codeCard(entry),
      ],
    );
  }

  Future<void> _scan() async {
    final result = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const _OtpScanner()));
    if (result == null || !mounted) return;
    try {
      final parsed = TotpService.parseUri(result);
      await widget.service.addAuthenticatorCode(
        issuer: parsed.issuer,
        account: parsed.account,
        secret: parsed.secret,
        digits: parsed.digits,
        period: parsed.period,
      );
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Authenticator code added securely.')),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not add QR code: $e')));
    }
  }

  Future<void> _manual() async {
    final issuer = TextEditingController();
    final account = TextEditingController();
    final secret = TextEditingController();
    final form = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Add authenticator'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: issuer,
                decoration: const InputDecoration(
                  labelText: 'Service / issuer',
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Enter a service name'
                    : null,
              ),
              TextFormField(
                controller: account,
                decoration: const InputDecoration(
                  labelText: 'Account (optional)',
                ),
              ),
              TextFormField(
                controller: secret,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(
                  labelText: 'Secret key (Base32)',
                ),
                validator: (v) {
                  try {
                    TotpService.normalizeSecret(v ?? '');
                    return null;
                  } catch (_) {
                    return 'Enter a valid Base32 secret';
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!form.currentState!.validate()) return;
              try {
                await widget.service.addAuthenticatorCode(
                  issuer: issuer.text,
                  account: account.text,
                  secret: secret.text,
                );
                if (dialog.mounted) Navigator.pop(dialog);
              } catch (_) {
                if (dialog.mounted)
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not save authenticator.'),
                    ),
                  );
              }
            },
            child: const Text('Save securely'),
          ),
        ],
      ),
    );
    issuer.dispose();
    account.dispose();
    secret.dispose();
  }

  Widget _codeCard(Map<String, dynamic> entry) {
    final secret = entry['secret'] as String;
    final digits = entry['digits'] as int? ?? 6;
    final period = entry['period'] as int? ?? 30;
    String code;
    try {
      code = TotpService.generate(secret, digits: digits, period: period);
    } on FormatException {
      code = 'Invalid secret';
    }
    final remaining = TotpService.secondsRemaining(period: period);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry['issuer']?.toString() ?? 'Authenticator',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Remove authenticator',
                onPressed: () => _confirmDelete(entry),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          if ((entry['account'] as String?)?.isNotEmpty == true) ...[
            const SizedBox(height: 4),
            Text(
              entry['account'].toString(),
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  code,
                  style: const TextStyle(
                    fontSize: 30,
                    letterSpacing: 5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Copy one-time code',
                onPressed: code.length == 6 || code.length == 8
                    ? () => copySensitiveText(context, code)
                    : null,
                icon: const Icon(Icons.copy),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: remaining / period,
            color: accent,
            backgroundColor: Colors.white12,
          ),
          const SizedBox(height: 5),
          Text(
            'Refreshes in $remaining seconds',
            style: const TextStyle(color: Colors.grey, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(Map<String, dynamic> entry) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Remove authenticator?'),
        content: Text('Remove ${entry['issuer']} from this vault?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (yes == true)
      await widget.service.deleteAuthenticatorCode(entry['id'] as String);
  }
}

class _OtpScanner extends StatefulWidget {
  const _OtpScanner();
  @override
  State<_OtpScanner> createState() => _OtpScannerState();
}

class _OtpScannerState extends State<_OtpScanner> {
  late final MobileScannerController _controller;
  bool _handled = false;
  String? _message;
  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
      formats: const [BarcodeFormat.qrCode],
    );
  }

  void _detect(BarcodeCapture capture) {
    if (_handled || !mounted) return;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value == null) continue;
      try {
        TotpService.parseUri(value);
        _handled = true;
        Navigator.of(context).pop(value);
        return;
      } on FormatException {
        if (mounted)
          setState(
            () =>
                _message = 'QR detected, but it is not a supported TOTP code.',
          );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan authenticator QR')),
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: _detect,
          errorBuilder: (context, error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.no_photography_outlined, size: 42),
                  const SizedBox(height: 12),
                  const Text('Camera unavailable'),
                  const SizedBox(height: 6),
                  Text(error.errorCode.name, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
        if (_message != null)
          Positioned(
            left: 20,
            right: 20,
            bottom: 28,
            child: Material(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_message!, textAlign: TextAlign.center),
              ),
            ),
          ),
      ],
    ),
  );
}

class GeneratorPanel extends StatefulWidget {
  const GeneratorPanel({super.key});
  @override
  State<GeneratorPanel> createState() => _GeneratorState();
}

class _GeneratorState extends State<GeneratorPanel> {
  int length = 20;
  bool uppercase = true, lowercase = true, numbers = true, symbols = true;
  String password = 'Tap generate to create a password';

  String get _characterPool {
    const lower = 'abcdefghijkmnpqrstuvwxyz';
    const upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    const nums = '23456789';
    const syms = r'!@#$%&*_-+=?';
    return (lowercase ? lower : '') +
        (uppercase ? upper : '') +
        (numbers ? nums : '') +
        (symbols ? syms : '');
  }

  void generate() {
    final pool = _characterPool;
    if (pool.isEmpty) return;
    final random = Random.secure();
    setState(
      () => password = List.generate(
        length,
        (_) => pool[random.nextInt(pool.length)],
      ).join(),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(22),
    children: [
      Text(
        'Password\ngenerator',
        style: Theme.of(context).textTheme.headlineLarge?.copyWith(
          fontWeight: FontWeight.w800,
          height: 1.05,
        ),
      ),
      const SizedBox(height: 8),
      const Text('Create a strong password for your next account.'),
      const SizedBox(height: 28),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'GENERATED PASSWORD',
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 1.4,
                color: Colors.grey,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 15),
            SelectableText(
              password,
              style: const TextStyle(
                fontSize: 17,
                height: 1.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (!password.startsWith('Tap generate'))
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: PasswordStrengthIndicator(password: password),
              ),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _characterPool.isEmpty ? null : generate,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Generate'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  onPressed: () {
                    if (password.startsWith('Tap generate')) return;
                    copySensitiveText(context, password);
                  },
                  icon: const Icon(Icons.copy),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 24),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          const Text('Password length'),
          Text('$length characters', style: const TextStyle(color: accent)),
        ],
      ),
      Slider(
        value: length.toDouble(),
        min: 8,
        max: 48,
        divisions: 40,
        onChanged: (v) => setState(() => length = v.round()),
      ),
      const SizedBox(height: 8),
      const Text(
        'CHARACTER TYPES',
        style: TextStyle(
          color: Colors.grey,
          fontSize: 10,
          letterSpacing: 1.3,
          fontWeight: FontWeight.w700,
        ),
      ),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Include uppercase (A–Z)'),
        value: uppercase,
        onChanged: (v) => setState(() => uppercase = v),
      ),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Include lowercase (a–z)'),
        value: lowercase,
        onChanged: (v) => setState(() => lowercase = v),
      ),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Include numbers (0–9)'),
        value: numbers,
        onChanged: (v) => setState(() => numbers = v),
      ),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: const Text('Include symbols (!@#)'),
        value: symbols,
        onChanged: (v) => setState(() => symbols = v),
      ),
      if (_characterPool.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Select at least one character type.',
            style: TextStyle(color: Colors.orange, fontSize: 12),
          ),
        ),
    ],
  );
}

Timer? _clipboardClearTimer;
DateTime? _clipboardExpiresAt;
String? _clipboardExpectedValue;

Future<void> _clearExpiredSensitiveClipboard() async {
  final expiresAt = _clipboardExpiresAt;
  final expectedValue = _clipboardExpectedValue;
  if (expiresAt == null ||
      expectedValue == null ||
      DateTime.now().isBefore(expiresAt)) {
    return;
  }
  try {
    final current = await Clipboard.getData(Clipboard.kTextPlain);
    // Never erase unrelated text copied after the password.
    if (current?.text == expectedValue) {
      await Clipboard.setData(const ClipboardData(text: ''));
    }
    _clipboardExpiresAt = null;
    _clipboardExpectedValue = null;
    _clipboardClearTimer?.cancel();
    _clipboardClearTimer = null;
  } catch (_) {
    // Keep the expiry so a resume can retry on restricted clipboard providers.
  }
}

Future<void> copySensitiveText(BuildContext context, String value) async {
  await Clipboard.setData(ClipboardData(text: value));
  _clipboardClearTimer?.cancel();
  _clipboardExpectedValue = value;
  _clipboardExpiresAt = DateTime.now().add(const Duration(seconds: 30));
  _clipboardClearTimer = Timer(const Duration(seconds: 30), () {
    _clearExpiredSensitiveClipboard();
  });
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied · clipboard clears in 30 seconds')),
    );
  }
}

class DataTransferPage extends StatefulWidget {
  const DataTransferPage({required this.service, super.key});
  final VaultService service;
  @override
  State<DataTransferPage> createState() => _DataTransferPageState();
}

class _DataTransferPageState extends State<DataTransferPage> {
  bool _busy = false;
  Future<void> _export(String format) async {
    setState(() => _busy = true);
    try {
      final bytes = switch (format) {
        'csv' => Uint8List.fromList(
          utf8.encode(widget.service.exportPortableCsv()),
        ),
        'json' => Uint8List.fromList(
          utf8.encode(widget.service.exportPortableJson()),
        ),
        'zip' => await widget.service.exportPortableZip(),
        _ => throw ArgumentError('Unsupported export format.'),
      };
      final path = await FilePicker.saveFile(
        dialogTitle: 'Export 2Password vault',
        fileName: '2password-export.$format',
        darwinOptions: DarwinOptions(saveExtensions: [format]),
        windowsOptions: WindowsOptions(saveExtensions: [format]),
        linuxOptions: LinuxOptions(saveExtensions: [format]),
        bytes: bytes,
      );
      if (mounted && path != null)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              format.toUpperCase() + ' export saved. Keep it private.',
            ),
          ),
        );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Export failed. No file was saved.')),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmPasskeyTransfer({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(confirmLabel),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _exportPasskeys() async {
    if (widget.service.passkeys.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('There are no passkeys to export.')),
      );
      return;
    }
    final skipped = widget.service.passkeysExcludedFromCxfExport;
    final confirmed = await _confirmPasskeyTransfer(
      title: 'Export passkeys?',
      message:
          'This creates a CXF 1.0 file containing private-key material for ${widget.service.passkeys.length - skipped} passkeys. Anyone who obtains this file may be able to use those passkeys. Save it only for an immediate trusted-provider transfer, then securely delete it. $skipped passkeys with non-zero signature counters will be excluded.',
      confirmLabel: 'Export passkeys',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      final document = widget.service.exportPasskeysCxf(
        accountUsername: '',
        accountEmail: '',
      );
      final path = await FilePicker.saveFile(
        dialogTitle: 'Export passkeys in CXF format',
        fileName: '2password-passkeys.cxf.json',
        darwinOptions: const DarwinOptions(saveExtensions: ['json']),
        windowsOptions: const WindowsOptions(saveExtensions: ['json']),
        linuxOptions: const LinuxOptions(saveExtensions: ['json']),
        bytes: Uint8List.fromList(utf8.encode(document)),
      );
      if (mounted && path != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Passkey export saved. Keep it secure and delete it after transfer.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Passkey export failed: ${error is FormatException ? error.message : 'unexpected error'}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importPasskeys() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked == null || !mounted) return;
    final bytes = await _readPickedFileBytes(picked);
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not read the selected passkey file.'),
        ),
      );
      return;
    }
    final confirmed = await _confirmPasskeyTransfer(
      title: 'Import passkeys?',
      message:
          'The selected CXF file contains private-key material. Import only from a provider you trust. Passkeys will be added to your encrypted vault; duplicates will be skipped.',
      confirmLabel: 'Import passkeys',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      final count = await widget.service.importPasskeysCxf(utf8.decode(bytes));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              count == 0
                  ? 'No new passkeys found. Duplicates were skipped.'
                  : '$count passkey(s) added to your encrypted vault.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Passkey import failed: ${error is FormatException ? error.message : 'invalid or unsupported file'}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['csv', 'json', 'zip'],
    );
    if (picked == null || !mounted) return;
    final file = picked;
    final bytes = await _readPickedFileBytes(file);
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read the selected file.')),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Import vault items?'),
        content: const Text(
          'Imported items will be added to your current vault. Existing items will not be replaced. Only import files you trust.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Import items'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.service.importPortableData(file.extension ?? '', bytes);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Items imported into your encrypted vault.'),
          ),
        );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Import failed: ' +
                  (error is FormatException
                      ? error.message
                      : 'invalid or unsupported file'),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Import & export')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Portable vault data',
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text(
          'Import common CSV and JSON exports, or a ZIP containing a 2Password JSON or CSV export. Imported items are added to this vault.',
          style: TextStyle(color: Colors.grey, height: 1.45),
        ),
        const SizedBox(height: 18),
        ListTile(
          leading: const Icon(Icons.file_upload_outlined),
          title: const Text('Import CSV, JSON, or ZIP'),
          subtitle: const Text('Adds records without replacing existing items'),
          onTap: _busy ? null : _import,
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.table_chart_outlined),
          title: const Text('Export CSV'),
          subtitle: const Text('Compatible tabular format · plaintext'),
          onTap: _busy ? null : () => _export('csv'),
        ),
        ListTile(
          leading: const Icon(Icons.data_object_outlined),
          title: const Text('Export JSON'),
          subtitle: const Text('Structured portable format · plaintext'),
          onTap: _busy ? null : () => _export('json'),
        ),
        ListTile(
          leading: const Icon(Icons.folder_zip_outlined),
          title: const Text('Export ZIP'),
          subtitle: const Text('Contains JSON and CSV exports · plaintext'),
          onTap: _busy ? null : () => _export('zip'),
        ),
        if (_busy) const LinearProgressIndicator(),
        const Divider(height: 28),
        Text(
          'Passkey migration · CXF 1.0',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          '${widget.service.passkeys.length} stored passkey(s) · ${widget.service.passkeysExcludedFromCxfExport} excluded from export by signature-counter rules',
          style: const TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 6),
        const Text(
          'Exchange passkeys with a compatible provider using the FIDO standard. CXF files contain private keys and must be handled as highly sensitive temporary data.',
          style: TextStyle(color: Colors.grey, height: 1.45),
        ),
        ListTile(
          leading: const Icon(Icons.key_outlined),
          title: const Text('Import passkeys (CXF JSON)'),
          subtitle: const Text(
            'Add compatible passkeys to the encrypted vault',
          ),
          onTap: _busy ? null : _importPasskeys,
        ),
        ListTile(
          leading: const Icon(Icons.ios_share_rounded),
          title: const Text('Export passkeys (CXF JSON)'),
          subtitle: const Text(
            'Creates a sensitive file with private-key material',
          ),
          onTap: _busy || widget.service.passkeys.isEmpty
              ? null
              : _exportPasskeys,
        ),
        const SizedBox(height: 18),
        const Text(
          'Security warning',
          style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'CSV, JSON, and ZIP exports are not encrypted. They include sensitive credentials and authenticator secrets. Store them securely, do not share them, and delete temporary copies when finished. For a protected recovery copy, use Encrypted backup (.2pvault) instead.',
          style: TextStyle(color: Colors.grey, height: 1.5),
        ),
      ],
    ),
  );
}
