package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.eventflow.domain.Connexion;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Message;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutConnexion;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.StatutUtilisateur;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.EtatConnexion;
import com.eventflow.dto.ProfilPublic;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.ConnexionRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.MessageRepository;
import com.eventflow.repository.ReservationRepository;
import com.eventflow.repository.UtilisateurRepository;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class NetworkingServiceTest {

    @Mock
    private UtilisateurRepository utilisateurs;

    @Mock
    private ConnexionRepository connexions;

    @Mock
    private MessageRepository messages;

    @Mock
    private EvenementRepository evenements;

    @Mock
    private ReservationRepository reservations;

    @Mock
    private NotificationService notifications;

    private NetworkingService service;
    private Utilisateur moi;
    private Utilisateur autre;

    @BeforeEach
    void preparer() {
        service = new NetworkingService(utilisateurs, connexions, messages, evenements, reservations, notifications);
        moi = utilisateur(1L, "Moi");
        autre = utilisateur(2L, "Autre");
    }

    private Utilisateur utilisateur(long id, String nom) {
        Utilisateur u = new Utilisateur();
        u.setId(id);
        u.setNom(nom);
        u.setRole(Role.PARTICIPANT);
        u.setStatut(StatutUtilisateur.ACTIF);
        return u;
    }

    private Connexion connexion(long id, Utilisateur demandeur, Utilisateur destinataire, StatutConnexion statut) {
        Connexion c = new Connexion();
        c.setId(id);
        c.setDemandeur(demandeur);
        c.setDestinataire(destinataire);
        c.setStatut(statut);
        return c;
    }

    private void autreExiste() {
        when(utilisateurs.findById(2L)).thenReturn(Optional.of(autre));
    }

    // ------------------------------------------------------------ demandes

    @Test
    void on_ne_peut_pas_se_connecter_a_soi_meme() {
        assertThrows(ApiException.class, () -> service.envoyerDemande(moi, 1L));
    }

    @Test
    void un_utilisateur_suspendu_est_introuvable() {
        autre.setStatut(StatutUtilisateur.SUSPENDU);
        autreExiste();

        assertThrows(ApiException.class, () -> service.envoyerDemande(moi, 2L));
    }

    @Test
    void envoie_une_nouvelle_demande() {
        autreExiste();
        when(connexions.entre(moi, autre)).thenReturn(List.of());
        when(connexions.save(any(Connexion.class))).thenAnswer(inv -> inv.getArgument(0));

        Connexion c = service.envoyerDemande(moi, 2L);

        assertEquals(StatutConnexion.EN_ATTENTE, c.getStatut());
        assertSame(moi, c.getDemandeur());
        assertSame(autre, c.getDestinataire());
    }

    @Test
    void une_demande_deja_envoyee_est_sans_effet() {
        autreExiste();
        Connexion existante = connexion(10L, moi, autre, StatutConnexion.EN_ATTENTE);
        when(connexions.entre(moi, autre)).thenReturn(List.of(existante));

        assertSame(existante, service.envoyerDemande(moi, 2L));
        verify(connexions, never()).save(any(Connexion.class));
    }

    @Test
    void une_demande_croisee_est_acceptee_automatiquement() {
        autreExiste();
        Connexion existante = connexion(10L, autre, moi, StatutConnexion.EN_ATTENTE);
        when(connexions.entre(moi, autre)).thenReturn(List.of(existante));
        when(connexions.save(any(Connexion.class))).thenAnswer(inv -> inv.getArgument(0));

        assertEquals(StatutConnexion.ACCEPTEE, service.envoyerDemande(moi, 2L).getStatut());
    }

    @Test
    void refuse_si_deja_connectes() {
        autreExiste();
        when(connexions.entre(moi, autre))
                .thenReturn(List.of(connexion(10L, moi, autre, StatutConnexion.ACCEPTEE)));

        assertThrows(ApiException.class, () -> service.envoyerDemande(moi, 2L));
    }

    @Test
    void apres_un_refus_on_peut_redemander() {
        autreExiste();
        Connexion refusee = connexion(10L, autre, moi, StatutConnexion.REFUSEE);
        when(connexions.entre(moi, autre)).thenReturn(List.of(refusee));
        when(connexions.save(any(Connexion.class))).thenAnswer(inv -> inv.getArgument(0));

        Connexion c = service.envoyerDemande(moi, 2L);

        assertEquals(StatutConnexion.EN_ATTENTE, c.getStatut());
        assertSame(moi, c.getDemandeur());
    }

    // ------------------------------------------------------------- reponses

    @Test
    void le_destinataire_accepte() {
        Connexion c = connexion(10L, autre, moi, StatutConnexion.EN_ATTENTE);
        when(connexions.findById(10L)).thenReturn(Optional.of(c));
        when(connexions.save(any(Connexion.class))).thenAnswer(inv -> inv.getArgument(0));

        Connexion r = service.repondre(moi, 10L, true);

        assertEquals(StatutConnexion.ACCEPTEE, r.getStatut());
        assertNotNull(r.getDateReponse());
    }

    @Test
    void le_destinataire_refuse() {
        Connexion c = connexion(10L, autre, moi, StatutConnexion.EN_ATTENTE);
        when(connexions.findById(10L)).thenReturn(Optional.of(c));
        when(connexions.save(any(Connexion.class))).thenAnswer(inv -> inv.getArgument(0));

        assertEquals(StatutConnexion.REFUSEE, service.repondre(moi, 10L, false).getStatut());
    }

    @Test
    void le_demandeur_ne_peut_pas_repondre_a_sa_propre_demande() {
        Connexion c = connexion(10L, moi, autre, StatutConnexion.EN_ATTENTE);
        when(connexions.findById(10L)).thenReturn(Optional.of(c));

        assertThrows(ApiException.class, () -> service.repondre(moi, 10L, true));
    }

    @Test
    void on_ne_repond_pas_deux_fois() {
        Connexion c = connexion(10L, autre, moi, StatutConnexion.ACCEPTEE);
        when(connexions.findById(10L)).thenReturn(Optional.of(c));

        assertThrows(ApiException.class, () -> service.repondre(moi, 10L, false));
    }

    // ------------------------------------------------------------- messages

    @Test
    void envoie_un_message_et_notifie_l_autre() {
        Connexion c = connexion(10L, moi, autre, StatutConnexion.ACCEPTEE);
        when(connexions.findById(10L)).thenReturn(Optional.of(c));
        when(messages.save(any(Message.class))).thenAnswer(inv -> inv.getArgument(0));

        Message m = service.envoyerMessage(moi, 10L, "  Salut !  ");

        assertEquals("Salut !", m.getContenu());
        verify(notifications).notifier(eq(autre), eq(TypeNotification.NOUVEAU_MESSAGE), anyString(), anyString());
    }

    @Test
    void refuse_un_message_vide_ou_trop_long() {
        assertThrows(ApiException.class, () -> service.envoyerMessage(moi, 10L, "   "));
        assertThrows(ApiException.class,
                () -> service.envoyerMessage(moi, 10L, "a".repeat(NetworkingService.MESSAGE_MAX + 1)));
    }

    @Test
    void un_tiers_ne_peut_pas_ecrire_dans_la_conversation() {
        Utilisateur tiers = utilisateur(3L, "Tiers");
        Connexion c = connexion(10L, moi, autre, StatutConnexion.ACCEPTEE);
        when(connexions.findById(10L)).thenReturn(Optional.of(c));

        assertThrows(ApiException.class, () -> service.envoyerMessage(tiers, 10L, "Coucou"));
        verify(messages, never()).save(any(Message.class));
    }

    @Test
    void pas_de_message_tant_que_la_connexion_n_est_pas_acceptee() {
        Connexion c = connexion(10L, moi, autre, StatutConnexion.EN_ATTENTE);
        when(connexions.findById(10L)).thenReturn(Optional.of(c));

        assertThrows(ApiException.class, () -> service.envoyerMessage(moi, 10L, "Coucou"));
    }

    @Test
    void lire_les_messages_marque_les_recus_comme_lus() {
        Connexion c = connexion(10L, moi, autre, StatutConnexion.ACCEPTEE);
        when(connexions.findById(10L)).thenReturn(Optional.of(c));
        when(messages.findByConnexionOrderByDateEnvoiAscIdAsc(c)).thenReturn(List.of());

        service.messages(moi, 10L);

        verify(messages).marquerLus(c, moi);
    }

    // ---------------------------------------------------- profils, participants

    @Test
    void le_profil_public_indique_la_relation() {
        autreExiste();
        Connexion c = connexion(10L, moi, autre, StatutConnexion.ACCEPTEE);
        when(connexions.entre(moi, autre)).thenReturn(List.of(c));

        ProfilPublic p = service.profilPublic(moi, 2L);

        assertEquals(EtatConnexion.CONNECTES, p.etat());
        assertEquals(10L, p.connexionId());
        assertEquals("Autre", p.nom());
    }

    @Test
    void relation_demande_envoyee_et_recue() {
        autreExiste();
        when(connexions.entre(moi, autre))
                .thenReturn(List.of(connexion(10L, moi, autre, StatutConnexion.EN_ATTENTE)));
        assertEquals(EtatConnexion.DEMANDE_ENVOYEE, service.profilPublic(moi, 2L).etat());
    }

    @Test
    void relation_demande_recue() {
        autreExiste();
        when(connexions.entre(moi, autre))
                .thenReturn(List.of(connexion(10L, autre, moi, StatutConnexion.EN_ATTENTE)));
        assertEquals(EtatConnexion.DEMANDE_RECUE, service.profilPublic(moi, 2L).etat());
    }

    private Evenement evenementApprouve(Utilisateur organisateur) {
        Evenement e = new Evenement();
        e.setId(5L);
        e.setStatut(StatutEvenement.APPROUVE);
        e.setOrganisateur(organisateur);
        return e;
    }

    private Reservation reservation(Evenement e, Utilisateur p) {
        Reservation r = new Reservation();
        r.setEvenement(e);
        r.setParticipant(p);
        r.setStatut(StatutReservation.CONFIRMEE);
        return r;
    }

    @Test
    void sans_reservation_on_ne_voit_pas_les_participants() {
        Evenement e = evenementApprouve(utilisateur(9L, "Orga"));
        when(evenements.findById(5L)).thenReturn(Optional.of(e));
        when(reservations.findByEvenementAndStatutOrderByDateReservationAsc(e, StatutReservation.CONFIRMEE))
                .thenReturn(List.of(reservation(e, autre)));

        assertThrows(ApiException.class, () -> service.participants(moi, 5L));
    }

    @Test
    void liste_les_autres_participants_sans_doublon() {
        Evenement e = evenementApprouve(utilisateur(9L, "Orga"));
        when(evenements.findById(5L)).thenReturn(Optional.of(e));
        when(reservations.findByEvenementAndStatutOrderByDateReservationAsc(e, StatutReservation.CONFIRMEE))
                .thenReturn(List.of(reservation(e, moi), reservation(e, autre), reservation(e, autre)));
        when(connexions.entre(moi, autre)).thenReturn(List.of());

        List<ProfilPublic> liste = service.participants(moi, 5L);

        assertEquals(1, liste.size());
        assertEquals(2L, liste.get(0).id());
        assertEquals(EtatConnexion.AUCUNE, liste.get(0).etat());
    }

    @Test
    void l_organisateur_voit_les_participants() {
        Evenement e = evenementApprouve(moi);
        when(evenements.findById(5L)).thenReturn(Optional.of(e));
        when(reservations.findByEvenementAndStatutOrderByDateReservationAsc(e, StatutReservation.CONFIRMEE))
                .thenReturn(List.of(reservation(e, autre)));
        when(connexions.entre(moi, autre)).thenReturn(List.of());

        assertEquals(1, service.participants(moi, 5L).size());
    }

    @Test
    void autre_est_l_interlocuteur_vu_de_chaque_cote() {
        Connexion c = connexion(10L, moi, autre, StatutConnexion.ACCEPTEE);
        assertSame(autre, NetworkingService.autre(c, moi));
        assertSame(moi, NetworkingService.autre(c, autre));
    }
}
