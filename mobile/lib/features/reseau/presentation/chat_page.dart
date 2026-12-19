import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../evenements/presentation/widgets.dart';
import '../domain/reseau.dart';
import 'reseau_providers.dart';

/// Conversation avec une connexion (BF-22).
/// Les nouveaux messages arrivent par interrogation du serveur toutes les 1,5 secondes.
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
  bool _envoi = false;

  @override
  void initState() {
    super.initState();
    _minuteur = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (mounted) ref.invalidate(messagesProvider(widget.connexionId));
    });
  }

  @override
  void dispose() {
    _minuteur?.cancel();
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
    final liste = messages.value;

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
