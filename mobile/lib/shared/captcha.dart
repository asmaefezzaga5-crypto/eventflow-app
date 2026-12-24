import 'dart:math';

import 'package:flutter/material.dart';

/// Vérification anti-robot simple (petite addition) à placer dans un [Form] :
/// `FormState.validate()` la contrôle comme n'importe quel autre champ.
///
/// Attention : c'est un contrôle côté application, pas un vrai captcha
/// vérifié par le serveur (reCAPTCHA demanderait des clés Google).
class CaptchaSimple extends StatefulWidget {
  const CaptchaSimple({super.key});

  @override
  State<CaptchaSimple> createState() => _CaptchaSimpleState();
}

class _CaptchaSimpleState extends State<CaptchaSimple> {
  final _alea = Random();
  final _reponse = TextEditingController();
  late int _a;
  late int _b;

  @override
  void initState() {
    super.initState();
    _generer();
  }

  @override
  void dispose() {
    _reponse.dispose();
    super.dispose();
  }

  void _generer() {
    _a = 1 + _alea.nextInt(9);
    _b = 1 + _alea.nextInt(9);
    _reponse.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text('$_a + $_b = ?',
              style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: theme.colorScheme.primary)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextFormField(
            controller: _reponse,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Je ne suis pas un robot',
              prefixIcon: Icon(Icons.shield_outlined),
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                int.tryParse((v ?? '').trim()) == _a + _b ? null : 'Mauvaise réponse',
          ),
        ),
        IconButton(
          tooltip: 'Autre question',
          onPressed: () => setState(_generer),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    );
  }
}
