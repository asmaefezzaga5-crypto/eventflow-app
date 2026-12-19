import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api.dart';
import '../../core/graphql_client.dart';
import '../admin/presentation/admin_categories_page.dart';
import '../admin/presentation/admin_dashboard_page.dart';
import '../admin/presentation/admin_moderation_page.dart';
import '../admin/presentation/admin_utilisateurs_page.dart';
import '../auth/domain/utilisateur.dart';
import '../auth/presentation/auth_controller.dart';
import '../carte/presentation/carte_page.dart';
import '../favoris/presentation/favoris_page.dart';
import '../notifications/presentation/notifications_page.dart';
import '../notifications/push_service.dart';
import '../organisateur/presentation/mes_evenements_page.dart';
import '../profil/presentation/profil_page.dart';
import '../reseau/presentation/reseau_page.dart';
import '../reseau/presentation/reseau_providers.dart';
import 'home_page.dart';

class _Onglet {
  const _Onglet(this.libelle, this.icone, this.iconeActive, this.page,
      {this.badge = 0});

  final String libelle;
  final IconData icone;
  final IconData iconeActive;
  final Widget page;
  final int badge;
}

/// Écran principal : la barre de navigation dépend du rôle de l'utilisateur.
///  - participant   : Accueil, Carte, Favoris, Réseau, Profil
///  - organisateur  : Accueil, Mes événements, Alertes, Profil
///  - administrateur: Tableau de bord, Utilisateurs, Modération, Catégories, Profil
class ShellPage extends ConsumerStatefulWidget {
  const ShellPage({super.key});

  @override
  ConsumerState<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends ConsumerState<ShellPage> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    PushService.demarrer(
      enregistrer: (jeton) => gqlMutation(
        ref.read(graphQLClientProvider),
        r'mutation($j: String!) { enregistrerJetonFcm(jeton: $j) }',
        {'j': jeton},
      ),
      rafraichir: () {
        if (!mounted) return;
        ref.invalidate(notificationsProvider);
        ref.invalidate(nbNonLuesProvider);
      },
    );
  }

  @override
  void dispose() {
    PushService.arreter();
    super.dispose();
  }

  List<_Onglet> _onglets(Role role, int nonLues, int demandes) {
    switch (role) {
      case Role.administrateur:
        return const [
          _Onglet('Activité', Icons.dashboard_outlined, Icons.dashboard,
              AdminDashboardPage()),
          _Onglet('Utilisateurs', Icons.people_outline, Icons.people,
              AdminUtilisateursPage()),
          _Onglet('Modération', Icons.fact_check_outlined, Icons.fact_check,
              AdminModerationPage()),
          _Onglet('Catégories', Icons.category_outlined, Icons.category,
              AdminCategoriesPage()),
          _Onglet('Profil', Icons.person_outline, Icons.person, ProfilPage()),
        ];
      case Role.organisateur:
        return [
          const _Onglet('Accueil', Icons.home_outlined, Icons.home, HomePage()),
          const _Onglet('Mes événements', Icons.event_note_outlined,
              Icons.event_note, MesEvenementsPage()),
          _Onglet('Alertes', Icons.notifications_outlined,
              Icons.notifications, const NotificationsPage(),
              badge: nonLues),
          const _Onglet('Profil', Icons.person_outline, Icons.person, ProfilPage()),
        ];
      case Role.participant:
        return [
          const _Onglet('Accueil', Icons.home_outlined, Icons.home, HomePage()),
          const _Onglet('Carte', Icons.map_outlined, Icons.map, CartePage()),
          const _Onglet('Favoris', Icons.favorite_border, Icons.favorite,
              FavorisPage()),
          _Onglet('Réseau', Icons.groups_outlined, Icons.groups,
              const ReseauPage(),
              badge: demandes),
          const _Onglet('Profil', Icons.person_outline, Icons.person, ProfilPage()),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authControllerProvider).value?.role ?? Role.participant;
    final nonLues = ref.watch(nbNonLuesProvider).value ?? 0;
    final demandes = role == Role.participant
        ? (ref.watch(demandesRecuesProvider).value?.length ?? 0)
        : 0;

    final onglets = _onglets(role, nonLues, demandes);
    final index = _index < onglets.length ? _index : 0;

    return Scaffold(
      body: onglets[index].page,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final o in onglets)
            NavigationDestination(
              icon: Badge(
                isLabelVisible: o.badge > 0,
                label: Text('${o.badge}'),
                child: Icon(o.icone),
              ),
              selectedIcon: Icon(o.iconeActive),
              label: o.libelle,
            ),
        ],
      ),
    );
  }
}
