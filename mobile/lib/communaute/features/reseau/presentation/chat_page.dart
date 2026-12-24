import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../../core/config.dart';
import '../../../core/graphql_client.dart';
import '../../evenements/presentation/widgets.dart';
import '../domain/reseau.dart';
import 'reseau_providers.dart';

/// Conversation avec une connexion (BF-22).
/// Temps réel : un WebSocket prévient dès qu'un message arrive (rechargement immédiat).
/// Secours : si le WebSocket est coupé, on interroge le serveur toutes les 1,5 s
/// (et toutes les 10 s quand le WebSocket fonctionne, par sécurité).
class ChatPage extends ConsumerStatefulWidget {
  const ChatPage({super.key, required this.connexionId, required this.nom});

  final String connexionId;
  final String nom;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final _texte = TextEditingController();
  Timer? _minuteur;
  Timer? _reconnexion;
  WebSocketChannel? _canal;
  StreamSubscription<dynamic>? _ecoute;
  bool _wsConnecte = false;
  bool _ferme = false;
  int _tic = 0;
  bool _envoi = false;

  @override
  void initState() {
    super.initState();
    _minuteur = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (!mounted) return;
      _tic++;
      // WebSocket OK : on ne recharge "par sécurité" qu'un tic sur 7 (~10 s).
      if (!_wsConnecte || _tic % 7 == 0) {
        ref.invalidate(messagesProvider(widget.connexionId));
      }
    });
    _connecterWs();
  }

  Uri _urlWs(String token) {
    final api = Uri.parse(Config.apiUrl);
    return Uri(
      scheme: api.scheme == 'https' ? 'wss' : 'ws',
      host: api.host,
      port: api.hasPort ? api.port : null,
      path: '/ws/chat',
      queryParameters: {'token': token, 'connexionId': widget.connexionId},
    );
  }

  Future<void> _connecterWs() async {
    if (_ferme) return;
    try {
      final token = await ref.read(tokenStorageProvider).lire();
      if (token == null || _ferme) return;
      final canal = WebSocketChannel.connect(_urlWs(token));
      await canal.ready;
      if (_ferme) {
        canal.sink.close();
        return;
      }
      _canal = canal;
      _wsConnecte = true;
      _ecoute = canal.stream.listen(
        (_) {
          if (mounted) ref.invalidate(messagesProvider(widget.connexionId));
        },
        onDone: _wsPerdu,
        onError: (_) => _wsPerdu(),
        cancelOnError: true,
      );
      // On recharge une fois : un message a pu arriver pendant la connexion.
      if (mounted) ref.invalidate(messagesProvider(widget.connexionId));
    } catch (e) {
      debugPrint('[WS] indisponible : $e (polling actif)');
      _wsPerdu();
    }
  }

  void _wsPerdu() {
    _wsConnecte = false;
    _ecoute?.cancel();
    _ecoute = null;
    _canal = null;
    if (_ferme) return;
    _reconnexion?.cancel();
    _reconnexion = Timer(const Duration(seconds: 4), _connecterWs);
  }

  @override
  void dispose() {
    _ferme = true;
    _minuteur?.cancel();
    _reconnexion?.cancel();
    _ecoute?.cancel();
    _canal?.sink.close();
    _texte.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    final contenu = _texte.text.trim();
    if (contenu.isEmpty || _envoi) return;
    final messager = ScaffoldMessenger.of(context);
    setState(() => _envoi = true);
    try {
      await ref
          .read(reseauRepositoryProvider)
          .envoyerMessage(widget.connexionId, contenu);
      _texte.clear();
      ref.invalidate(messagesProvider(widget.connexionId));
    } catch (e) {
      messager.showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final messages = ref.watch(messagesProvider(widget.connexionId));
    final liste = messages.valueOrNull;

    return Scaffold(
      appBar: AppBar(title: Text(widget.nom)),
      body: Column(
        children: [
          Expanded(
            child: liste == null
                ? (messages.hasError
                    ? ErreurAvecRetry(
                        message: messages.error.toString(),
                        onRetry: () => ref
                            .invalidate(messagesProvider(widget.connexionId)))
                    : const Center(child: CircularProgressIndicator()))
                : liste.isEmpty
                    ? const Center(child: Text('Écrivez le premier message 👋'))
                    : ListView.builder(
                        reverse: true, // le plus récent reste en bas
                        padding: const EdgeInsets.all(16),
                        itemCount: liste.length,
                        itemBuilder: (_, i) =>
                            _Bulle(liste[liste.length - 1 - i]),
                      ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              color: theme.colorScheme.surface,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _texte,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _envoyer(),
                      decoration: const InputDecoration(
                        hintText: 'Votre message…',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Envoyer',
                    onPressed: _envoi ? null : _envoyer,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bulle extends StatelessWidget {
  const _Bulle(this.m);

  final MessageApp m;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heure =
        '${m.dateEnvoi.hour.toString().padLeft(2, '0')}:${m.dateEnvoi.minute.toString().padLeft(2, '0')}';
    return Align(
      alignment: m.moi ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: m.moi ? theme.colorScheme.primary : theme.colorScheme.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(m.moi ? 18 : 4),
            bottomRight: Radius.circular(m.moi ? 4 : 18),
          ),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 6,
                offset: const Offset(0, 2)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(m.contenu,
                style: TextStyle(
                    color: m.moi ? Colors.white : theme.colorScheme.onSurface)),
            const SizedBox(height: 4),
            Text(heure,
                style: TextStyle(
                    fontSize: 10,
                    color: m.moi ? Colors.white70 : theme.colorScheme.outline)),
          ],
        ),
      ),
    );
  }
}
