import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../services/ai/ai_settings.dart';
import '../services/ai/claude_client.dart';
import '../services/ai/grok_client.dart';
import '../services/auth_service.dart';
import '../l10n/l10n.dart';

const _green = Color(0xFF00FF41);

/// Settings block for the AI connection: your own Claude, Gemini or Grok key
/// (by QR or paste), the model, a test, and off. With [showAccount] it also
/// shows the optional Google account.
class AiAccountPanel extends StatefulWidget {
  const AiAccountPanel({super.key, this.showAccount = true});

  /// The personal build shows the Google account here. The store build has
  /// its own profile section in Settings.
  final bool showAccount;

  @override
  State<AiAccountPanel> createState() => _AiAccountPanelState();
}

class _AiAccountPanelState extends State<AiAccountPanel> {
  bool _testing = false;
  bool _signingIn = false;

  void _snack(String msg, {Color? color}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
  }

  Future<void> _apply(String raw) async {
    final payload = AiKeyPayload.parse(raw);
    if (payload == null) {
      _snack(context.l10n.aiPanelBadCode, color: Colors.orange);
      return;
    }
    await AiSettings.instance.applyPayload(payload);
    _snack(
        payload.provider == AiProvider.claude
            ? context.l10n.aiPanelClaudeSaved
            : payload.provider == AiProvider.grok
                ? context.l10n.aiPanelGrokSaved
                : context.l10n.aiPanelGeminiSaved,
        color: _green);
    if (payload.provider != AiProvider.gemini) _test();
  }

  Future<void> _scan() async {
    final raw = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const _KeyScanPage()));
    if (raw != null) await _apply(raw);
  }

  Future<void> _paste() async {
    final ctrl = TextEditingController();
    final clip = await Clipboard.getData('text/plain');
    if (clip?.text != null && AiKeyPayload.parse(clip!.text!) != null) ctrl.text = clip.text!.trim();
    if (!mounted) return;
    final raw = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF121212),
        title: Text(context.l10n.aiPanelPasteTitle, style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(hintText: _keyHint(AiSettings.instance.provider), hintStyle: const TextStyle(color: Colors.white38)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(context.l10n.aiPanelCancel)),
          TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: Text(context.l10n.aiPanelSave, style: TextStyle(color: _green))),
        ],
      ),
    );
    ctrl.dispose();
    if (raw != null && raw.trim().isNotEmpty) await _apply(raw);
  }

  /// What a key for this provider starts with.
  static String _keyHint(AiProvider p) => p == AiProvider.gemini
      ? 'AIza...'
      : p == AiProvider.grok
          ? 'xai-...'
          : 'sk-ant-...';

  Future<void> _testGrok() async {
    final s = AiSettings.instance;
    if (!s.hasGrokKey) {
      _snack(context.l10n.aiPanelNoKey, color: Colors.orange);
      return;
    }
    setState(() => _testing = true);
    final client = GrokClient(apiKey: s.grokKey, model: s.grokModel);
    try {
      final name = await client.verify();
      _snack(context.l10n.aiPanelConnected(name), color: _green);
    } on ClaudeException catch (e) {
      _snack(e.userMessage, color: Colors.redAccent);
    } finally {
      client.close();
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _test() async {
    final s = AiSettings.instance;
    if (s.provider == AiProvider.grok) return _testGrok();
    if (!s.hasClaudeKey) {
      _snack(context.l10n.aiPanelNoKey, color: Colors.orange);
      return;
    }
    setState(() => _testing = true);
    final client = ClaudeClient(apiKey: s.claudeKey, model: s.claudeModel);
    try {
      final name = await client.verify();
      _snack(context.l10n.aiPanelConnected(name), color: _green);
    } on ClaudeException catch (e) {
      _snack(e.userMessage, color: Colors.redAccent);
    } finally {
      client.close();
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _googleSignIn(AuthService auth) async {
    setState(() => _signingIn = true);
    try {
      final cred = await auth.signInWithGoogle();
      if (cred?.user != null) _snack(context.l10n.aiPanelSignedInAs('${cred!.user!.email ?? cred.user!.displayName}'), color: _green);
    } catch (e) {
      _snack(e.toString(), color: Colors.redAccent);
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  String _modelNote(AppLocalizations l, ClaudeModelOption m) {
    switch (m.id) {
      case 'claude-sonnet-5-5':
        return l.aiPanelNoteSonnet;
      case 'claude-opus-5-5':
        return l.aiPanelNoteOpus;
      case 'claude-haiku-5-5':
        return l.aiPanelNoteHaiku;
    }
    return m.note;
  }

  String _statusLine(AppLocalizations l, AiSettings s) {
    switch (s.provider) {
      case AiProvider.off:
        return l.aiPanelStatusOff;
      case AiProvider.claude:
        final model = kClaudeModels.firstWhere((m) => m.id == s.claudeModel, orElse: () => kClaudeModels.first);
        return s.hasClaudeKey ? l.aiPanelStatusClaudeReady(model.label, AiSettings.maskKey(s.claudeKey)) : l.aiPanelStatusClaudeNoKey;
      case AiProvider.gemini:
        return s.hasGeminiKey ? l.aiPanelStatusGeminiReady(AiSettings.maskKey(s.effectiveGeminiKey)) : l.aiPanelStatusGeminiNoKey;
      case AiProvider.grok:
        return s.hasGrokKey ? l.aiPanelStatusGrokReady(AiSettings.maskKey(s.grokKey)) : l.aiPanelStatusGrokNoKey;
    }
  }

  BoxDecoration get _card => BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      );

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 4),
        child: Text(t, style: const TextStyle(color: _green, fontWeight: FontWeight.bold, letterSpacing: 1.5, fontSize: 13)),
      );

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<AiSettings>();
    final auth = context.watch<AuthService>();
    final user = auth.currentUser; // same FirebaseAuth user, via the provider (mockable)
    final l = context.l10n;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(l.aiPanelHeader),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _card,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Icon(ai.isReady ? Icons.check_circle : Icons.key_off, color: ai.isReady ? _green : Colors.amber, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(_statusLine(l, ai), style: const TextStyle(color: Colors.white, fontSize: 13))),
              ]),
              const SizedBox(height: 12),
              SegmentedButton<AiProvider>(
                // No check mark: it squeezed "Claude" onto two lines.
                showSelectedIcon: false,
                segments: [
                  const ButtonSegment(value: AiProvider.claude, label: Text('Claude')),
                  const ButtonSegment(value: AiProvider.gemini, label: Text('Gemini')),
                  const ButtonSegment(value: AiProvider.grok, label: Text('Grok')),
                  ButtonSegment(value: AiProvider.off, label: Text(l.aiPanelOff)),
                ],
                selected: {ai.provider},
                onSelectionChanged: (v) => ai.setProvider(v.first),
              ),
              if (ai.provider == AiProvider.claude) ...[
                const SizedBox(height: 12),
                Text(l.aiPanelModel, style: TextStyle(color: Colors.white70, fontSize: 12)),
                for (final m in kClaudeModels)
                  RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    activeColor: _green,
                    value: m.id,
                    groupValue: ai.claudeModel,
                    onChanged: (v) => ai.setClaudeModel(v!),
                    title: Text(m.label, style: const TextStyle(color: Colors.white)),
                    subtitle: Text(_modelNote(l, m), style: const TextStyle(color: Colors.white54, fontSize: 11)),
                  ),
              ],
              const SizedBox(height: 8),
              if (kIsWeb)
                // The web demo keeps no keys: it has no secure storage.
                Text(l.aiPanelWebNote, style: const TextStyle(color: Colors.white70, fontSize: 12))
              else
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.black),
                  onPressed: _scan,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: Text(l.aiPanelScanKey),
                ),
                OutlinedButton.icon(onPressed: _paste, icon: const Icon(Icons.content_paste), label: Text(l.aiPanelPasteKey)),
                if ((ai.provider == AiProvider.claude && ai.hasClaudeKey) || (ai.provider == AiProvider.grok && ai.hasGrokKey))
                  OutlinedButton.icon(
                    onPressed: _testing ? null : _test,
                    icon: _testing ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.wifi_tethering),
                    label: Text(l.aiPanelTest),
                  ),
                if ((ai.provider == AiProvider.claude && ai.hasClaudeKey) || (ai.provider == AiProvider.gemini && ai.hasGeminiKey) || (ai.provider == AiProvider.grok && ai.hasGrokKey))
                  TextButton(
                    onPressed: () async {
                      await ai.forgetKey(ai.provider);
                      _snack(context.l10n.aiPanelKeyRemoved);
                    },
                    child: Text(l.aiPanelForgetKey, style: TextStyle(color: Colors.redAccent)),
                  ),
              ]),
              const SizedBox(height: 8),
              Text(
                l.aiPanelFastest,
                style: TextStyle(color: Colors.white38, fontSize: 11),
              ),
            ],
          ),
        ),
        if (widget.showAccount) ...[
        const SizedBox(height: 24),
        _header(l.aiPanelAccount),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _card,
          child: user == null
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(l.aiPanelGuest, style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
                    onPressed: _signingIn ? null : () => _googleSignIn(auth),
                    icon: _signingIn ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login),
                    label: Text(l.aiPanelGoogle),
                  ),
                ])
              : Row(children: [
                  const Icon(Icons.verified_user, color: _green),
                  const SizedBox(width: 10),
                  Expanded(child: Text(user.email ?? user.displayName ?? l.aiPanelSignedIn, style: const TextStyle(color: Colors.white))),
                  TextButton(
                    onPressed: () async {
                      await auth.signOut();
                      if (mounted) setState(() {});
                    },
                    child: Text(l.aiPanelSignOut, style: TextStyle(color: Colors.redAccent)),
                  ),
                ]),
        ),
        ],
        const SizedBox(height: 30),
      ],
    );
  }
}

class _KeyScanPage extends StatefulWidget {
  const _KeyScanPage();

  @override
  State<_KeyScanPage> createState() => _KeyScanPageState();
}

class _KeyScanPageState extends State<_KeyScanPage> {
  final MobileScannerController _controller = MobileScannerController();
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(context.l10n.aiPanelScanTitle),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Stack(children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            if (_done) return;
            for (final b in capture.barcodes) {
              final raw = b.rawValue;
              if (raw != null && AiKeyPayload.parse(raw) != null) {
                _done = true;
                Navigator.of(context).pop(raw);
                return;
              }
            }
          },
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              context.l10n.aiPanelScanHint,
              style: const TextStyle(color: Colors.white, backgroundColor: Colors.black54),
            ),
          ),
        ),
      ]),
    );
  }
}
