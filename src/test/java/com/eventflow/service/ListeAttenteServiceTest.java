package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutAttente;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.DemandeAttente;
import com.eventflow.dto.SituationAttente;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.EntreeListeAttenteRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class ListeAttenteServiceTest {

    @Mock
    private EntreeListeAttenteRepository attente;
    @Mock
    private EvenementRepository evenements;
    @Mock
    private ReservationRepository reservations;
    @Mock
    private ReservationService reservationService;
    @Mock
    private NotificationService notifications;

    private ListeAttenteService service;
    private Utilisateur participant;
    private Utilisateur organisateur;
    private Evenement evenement;

    @BeforeEach
    void preparer() {
        service = new ListeAttenteService(attente, evenements, reservations, reservationService, notifications, 60);

        participant = utilisateur(7L, "Sara", Role.PARTICIPANT);
        organisateur = utilisateur(1L, "Orga", Role.ORGANISATEUR);

        evenement = new Evenement();
        evenement.setId(1L);
        evenement.setTitre("Conference IA");
        evenement.setStatut(StatutEvenement.APPROUVE);
        evenement.setCapacite(10);
        evenement.setPlacesDisponibles(0);
        evenement.setDateDebut(LocalDateTime.now().plusDays(5));
        evenement.setOrganisateur(organisateur);

        lenient().when(evenements.findByIdForUpdate(1L)).thenReturn(Optional.of(evenement));
        lenient().when(evenements.findById(1L)).thenReturn(Optional.of(evenement));
        lenient().when(attente.save(any(EntreeListeAttente.class))).thenAnswer(inv -> {
            EntreeListeAttente a = inv.getArgument(0);
            if (a.getId() == null) {
                a.setId(50L);
            }
            return a;
        });
    }

    private Utilisateur utilisateur(Long id, String nom, Role role) {
        Utilisateur u = new Utilisateur();
        u.setId(id);
        u.setNom(nom);
        u.setRole(role);
        return u;
    }

    private EntreeListeAttente entree(int nombrePlaces) {
        return entree(50L, participant, nombrePlaces, StatutAttente.EN_ATTENTE);
    }

    private EntreeListeAttente entree(Long id, Utilisateur p, int nombrePlaces, StatutAttente statut) {
        EntreeListeAttente e = new EntreeListeAttente();
        e.setId(id);
        e.setParticipant(p);
        e.setEvenement(evenement);
        e.setNombrePlaces(nombrePlaces);
        e.setStatut(statut);
        return e;
    }

    private void tete(EntreeListeAttente... suite) {
        var suivants = new java.util.ArrayList<Optional<EntreeListeAttente>>();
        for (int i = 1; i < suite.length; i++) {
            suivants.add(Optional.of(suite[i]));
        }
        suivants.add(Optional.empty());
        when(attente.findFirstByEvenementAndStatutOrderByIdAsc(evenement, StatutAttente.EN_ATTENTE))
                .thenReturn(Optional.of(suite[0]), suivants.toArray(new Optional[0]));
    }

    private void demandeOuverte(Utilisateur p, EntreeListeAttente e) {
        lenient().when(attente.findFirstByParticipantAndEvenementAndStatutInOrderByIdDesc(
                eq(p), eq(evenement), anyCollection())).thenReturn(Optional.ofNullable(e));
    }

    // ------------------------------------------------ tests d'origine (assertions adaptees signalees)

    @Test
    void on_rejoint_la_liste_quand_l_evenement_est_complet() {
        EntreeListeAttente e = service.rejoindre(1L, 2, participant);

        assertEquals(2, e.getNombrePlaces());
        assertEquals(StatutAttente.EN_ATTENTE, e.getStatut());
        verify(attente).save(any(EntreeListeAttente.class));
        verify(notifications).notifier(eq(participant), eq(TypeNotification.CONFIRMATION), anyString(), anyString());
    }

    @Test
    void on_ne_rejoint_pas_la_liste_si_des_places_sont_disponibles() {
        evenement.setPlacesDisponibles(5);
        assertThrows(ApiException.class, () -> service.rejoindre(1L, 2, participant));
        verify(attente, never()).save(any(EntreeListeAttente.class));
    }

    @Test
    void on_ne_s_inscrit_pas_deux_fois() {
        // ADAPTE : la regle d'unicite porte sur les demandes OUVERTES (EN_ATTENTE ou PROPOSEE)
        lenient().when(attente.existsByParticipantAndEvenementAndStatutIn(eq(participant), eq(evenement),
                anyCollection())).thenReturn(true);
        assertThrows(ApiException.class, () -> service.rejoindre(1L, 1, participant));
    }

    @Test
    void le_premier_de_la_liste_est_promu_quand_une_place_se_libere() {
        // ADAPTE : avec un delai de confirmation, le premier est PROPOSE (place retenue), pas encore reserve
        evenement.setPlacesDisponibles(3);
        EntreeListeAttente tete = entree(2);
        tete(tete);

        int promus = service.promouvoir(1L);

        assertEquals(1, promus);
        assertEquals(StatutAttente.PROPOSEE, tete.getStatut());
        assertEquals(1, evenement.getPlacesDisponibles(), "les 2 places proposees sont retenues");
        assertNotNull(tete.getDateLimiteConfirmation());
        assertTrue(tete.getDateLimiteConfirmation().isAfter(LocalDateTime.now().plusMinutes(59)));
        verify(reservationService, never()).creerReservationConfirmee(any(), anyInt(), any());
        verify(attente, never()).delete(any(EntreeListeAttente.class));
        verify(notifications).notifier(eq(participant), eq(TypeNotification.PLACE_LIBEREE), anyString(), anyString());
    }

    @Test
    void la_file_attend_si_le_premier_demande_plus_de_places_que_disponible() {
        evenement.setPlacesDisponibles(1);
        tete(entree(2));

        int promus = service.promouvoir(1L);

        assertEquals(0, promus);
        assertEquals(1, evenement.getPlacesDisponibles());
        verify(reservationService, never()).creerReservationConfirmee(any(), anyInt(), any());
    }

    @Test
    void aucune_promotion_pour_un_evenement_non_approuve() {
        evenement.setStatut(StatutEvenement.ANNULE);
        evenement.setPlacesDisponibles(5);
        assertEquals(0, service.promouvoir(1L));
        verify(reservationService, never()).creerReservationConfirmee(any(), anyInt(), any());
    }

    // ------------------------------------------------ nouveaux comportements

    @Test
    void avec_un_delai_nul_l_attribution_reste_immediate_comme_avant() {
        ListeAttenteService immediat =
                new ListeAttenteService(attente, evenements, reservations, reservationService, notifications, 0);
        evenement.setPlacesDisponibles(3);
        EntreeListeAttente tete = entree(2);
        tete(tete);
        Reservation reservation = new Reservation();
        when(reservationService.creerReservationConfirmee(evenement, 2, participant)).thenReturn(reservation);

        int promus = immediat.promouvoir(1L);

        assertEquals(1, promus);
        verify(reservationService).creerReservationConfirmee(evenement, 2, participant);
        assertEquals(StatutAttente.CONFIRMEE, tete.getStatut());
        assertEquals(reservation, tete.getReservation());
        assertNotNull(tete.getDateCloture());
        verify(attente, never()).delete(any(EntreeListeAttente.class));
    }

    @Test
    void on_ne_rejoint_pas_la_liste_avec_une_reservation_deja_confirmee() {
        when(reservations.existsByParticipantAndEvenementAndStatut(participant, evenement,
                StatutReservation.CONFIRMEE)).thenReturn(true);
        assertThrows(ApiException.class, () -> service.rejoindre(1L, 1, participant));
        verify(attente, never()).save(any(EntreeListeAttente.class));
    }

    @Test
    void le_rang_compte_les_demandes_en_attente_avant_la_sienne() {
        EntreeListeAttente e = entree(1);
        e.setId(60L);
        when(attente.countByEvenementAndStatutAndIdLessThan(evenement, StatutAttente.EN_ATTENTE, 60L)).thenReturn(2L);

        assertEquals(3, service.rang(e));

        e.setStatut(StatutAttente.PROPOSEE);
        assertEquals(0, service.rang(e), "hors de la file, le rang vaut 0");
    }

    @Test
    void la_place_proposee_est_confirmee_et_les_places_retenues_deviennent_une_reservation() {
        EntreeListeAttente proposee = entree(50L, participant, 2, StatutAttente.PROPOSEE);
        proposee.setDateLimiteConfirmation(LocalDateTime.now().plusMinutes(30));
        demandeOuverte(participant, proposee);
        evenement.setPlacesDisponibles(0); // 2 places retenues, deja deduites
        Reservation reservation = new Reservation();
        AtomicInteger placesAuMomentDeLaReservation = new AtomicInteger(-1);
        doAnswer(inv -> {
            placesAuMomentDeLaReservation.set(evenement.getPlacesDisponibles());
            return reservation;
        }).when(reservationService).creerReservationConfirmee(evenement, 2, participant);

        Reservation resultat = service.confirmer(1L, participant);

        assertEquals(reservation, resultat);
        assertEquals(2, placesAuMomentDeLaReservation.get(), "les places retenues sont rendues juste avant la reservation");
        assertEquals(StatutAttente.CONFIRMEE, proposee.getStatut());
        assertEquals(reservation, proposee.getReservation());
        assertNotNull(proposee.getDateCloture());
        verify(notifications).notifier(eq(participant), eq(TypeNotification.CONFIRMATION), anyString(), anyString());
    }

    @Test
    void la_confirmation_apres_l_echeance_est_refusee() {
        EntreeListeAttente proposee = entree(50L, participant, 1, StatutAttente.PROPOSEE);
        proposee.setDateLimiteConfirmation(LocalDateTime.now().minusMinutes(1));
        demandeOuverte(participant, proposee);

        assertThrows(ApiException.class, () -> service.confirmer(1L, participant));

        assertEquals(StatutAttente.PROPOSEE, proposee.getStatut(), "l'expiration est traitee par la tache planifiee");
        verify(reservationService, never()).creerReservationConfirmee(any(), anyInt(), any());
    }

    @Test
    void on_ne_confirme_pas_sans_proposition() {
        demandeOuverte(participant, null);
        assertThrows(ApiException.class, () -> service.confirmer(1L, participant));
        verify(reservationService, never()).creerReservationConfirmee(any(), anyInt(), any());
    }

    @Test
    void on_ne_confirme_pas_avec_une_demande_seulement_en_attente() {
        // la requete ne cherche que le statut PROPOSEE : une demande EN_ATTENTE n'est jamais confirmable
        demandeOuverte(participant, null);
        assertThrows(ApiException.class, () -> service.confirmer(1L, participant));
    }

    @Test
    void on_ne_confirme_pas_si_une_reservation_confirmee_existe_deja() {
        EntreeListeAttente proposee = entree(50L, participant, 1, StatutAttente.PROPOSEE);
        proposee.setDateLimiteConfirmation(LocalDateTime.now().plusMinutes(30));
        demandeOuverte(participant, proposee);
        when(reservations.existsByParticipantAndEvenementAndStatut(participant, evenement,
                StatutReservation.CONFIRMEE)).thenReturn(true);

        assertThrows(ApiException.class, () -> service.confirmer(1L, participant));
        verify(reservationService, never()).creerReservationConfirmee(any(), anyInt(), any());
    }

    @Test
    void quitter_la_file_garde_la_demande_dans_l_historique() {
        EntreeListeAttente enAttente = entree(1);
        demandeOuverte(participant, enAttente);

        assertTrue(service.quitter(1L, participant));

        assertEquals(StatutAttente.ANNULEE, enAttente.getStatut());
        assertNotNull(enAttente.getDateCloture());
        assertEquals(0, evenement.getPlacesDisponibles());
        verify(attente, never()).delete(any(EntreeListeAttente.class));
    }

    @Test
    void refuser_une_place_proposee_rend_les_places_et_avance_la_file() {
        EntreeListeAttente proposee = entree(50L, participant, 2, StatutAttente.PROPOSEE);
        demandeOuverte(participant, proposee);
        Utilisateur suivant = utilisateur(8L, "Omar", Role.PARTICIPANT);
        EntreeListeAttente prochaine = entree(51L, suivant, 1, StatutAttente.EN_ATTENTE);
        tete(prochaine);

        service.quitter(1L, participant);

        assertEquals(StatutAttente.ANNULEE, proposee.getStatut());
        assertEquals(StatutAttente.PROPOSEE, prochaine.getStatut(), "la place rendue est proposee au suivant");
        assertEquals(1, evenement.getPlacesDisponibles(), "2 places rendues, 1 retenue pour le suivant");
    }

    @Test
    void quitter_sans_demande_ouverte_est_refuse() {
        demandeOuverte(participant, null);
        assertThrows(ApiException.class, () -> service.quitter(1L, participant));
    }

    @Test
    void une_proposition_expiree_rend_les_places_puis_propose_au_suivant() {
        EntreeListeAttente expiree = entree(50L, participant, 2, StatutAttente.PROPOSEE);
        expiree.setDateLimiteConfirmation(LocalDateTime.now().minusMinutes(5));
        when(attente.findByEvenementAndStatutAndDateLimiteConfirmationBefore(eq(evenement),
                eq(StatutAttente.PROPOSEE), any(LocalDateTime.class))).thenReturn(List.of(expiree));
        Utilisateur suivant = utilisateur(8L, "Omar", Role.PARTICIPANT);
        EntreeListeAttente prochaine = entree(51L, suivant, 2, StatutAttente.EN_ATTENTE);
        tete(prochaine);

        int expirees = service.expirerPourEvenement(1L);

        assertEquals(1, expirees);
        assertEquals(StatutAttente.EXPIREE, expiree.getStatut());
        assertNotNull(expiree.getDateCloture());
        assertEquals(StatutAttente.PROPOSEE, prochaine.getStatut());
        assertEquals(0, evenement.getPlacesDisponibles(), "2 places rendues puis retenues pour le suivant");
        verify(notifications).notifier(eq(participant), eq(TypeNotification.CONFIRMATION), anyString(), anyString());
        verify(notifications).notifier(eq(suivant), eq(TypeNotification.PLACE_LIBEREE), anyString(), anyString());
    }

    @Test
    void sans_proposition_expiree_rien_ne_change() {
        when(attente.findByEvenementAndStatutAndDateLimiteConfirmationBefore(eq(evenement),
                eq(StatutAttente.PROPOSEE), any(LocalDateTime.class))).thenReturn(List.of());

        assertEquals(0, service.expirerPourEvenement(1L));
        assertEquals(0, evenement.getPlacesDisponibles());
        verify(attente, never()).save(any(EntreeListeAttente.class));
    }

    @Test
    void les_demandes_d_un_participant_deja_reserve_sont_closes_sans_consommer_de_place() {
        evenement.setPlacesDisponibles(1);
        Utilisateur dejaReserve = utilisateur(8L, "Omar", Role.PARTICIPANT);
        EntreeListeAttente bloquee = entree(51L, dejaReserve, 1, StatutAttente.EN_ATTENTE);
        EntreeListeAttente valable = entree(52L, participant, 1, StatutAttente.EN_ATTENTE);
        tete(bloquee, valable);
        when(reservations.existsByParticipantAndEvenementAndStatut(dejaReserve, evenement,
                StatutReservation.CONFIRMEE)).thenReturn(true);

        int promus = service.promouvoir(1L);

        assertEquals(1, promus);
        assertEquals(StatutAttente.ANNULEE, bloquee.getStatut());
        assertEquals(StatutAttente.PROPOSEE, valable.getStatut());
        assertEquals(0, evenement.getPlacesDisponibles());
    }

    // ------------------------------------------------ organisateur

    @Test
    void l_organisateur_propose_la_place_au_prochain_avec_les_memes_regles() {
        evenement.setPlacesDisponibles(2);
        EntreeListeAttente tete = entree(2);
        tete(tete);

        DemandeAttente demande = service.promouvoirSuivant(1L, organisateur);

        assertEquals(StatutAttente.PROPOSEE, demande.statut());
        assertEquals("Sara", demande.participantNom());
        assertEquals(0, evenement.getPlacesDisponibles());
        verify(reservationService, never()).creerReservationConfirmee(any(), anyInt(), any());
    }

    @Test
    void la_promotion_manuelle_respecte_l_ordre_et_les_places_disponibles() {
        evenement.setPlacesDisponibles(1);
        EntreeListeAttente tete = entree(2);
        when(attente.findFirstByEvenementAndStatutOrderByIdAsc(evenement, StatutAttente.EN_ATTENTE))
                .thenReturn(Optional.of(tete));

        ApiException e = assertThrows(ApiException.class, () -> service.promouvoirSuivant(1L, organisateur));

        assertTrue(e.getMessage().contains("2 place(s)") && e.getMessage().contains("1"));
        assertEquals(StatutAttente.EN_ATTENTE, tete.getStatut());
        assertEquals(1, evenement.getPlacesDisponibles());
    }

    @Test
    void la_promotion_manuelle_sans_demande_en_attente_est_refusee() {
        evenement.setPlacesDisponibles(2);
        when(attente.findFirstByEvenementAndStatutOrderByIdAsc(evenement, StatutAttente.EN_ATTENTE))
                .thenReturn(Optional.empty());
        assertThrows(ApiException.class, () -> service.promouvoirSuivant(1L, organisateur));
    }

    @Test
    void la_promotion_manuelle_est_refusee_pour_un_evenement_non_approuve() {
        evenement.setStatut(StatutEvenement.ANNULE);
        evenement.setPlacesDisponibles(2);
        assertThrows(ApiException.class, () -> service.promouvoirSuivant(1L, organisateur));
    }

    @Test
    void seul_le_proprietaire_gere_la_liste_d_attente() {
        Utilisateur autre = utilisateur(2L, "Autre", Role.ORGANISATEUR);
        Utilisateur admin = utilisateur(3L, "Admin", Role.ADMINISTRATEUR);

        assertThrows(ApiException.class, () -> service.promouvoirSuivant(1L, autre));
        assertThrows(ApiException.class, () -> service.promouvoirSuivant(1L, participant));
        assertThrows(ApiException.class, () -> service.situation(1L, autre));
        assertThrows(ApiException.class, () -> service.situation(1L, admin));
        assertThrows(ApiException.class, () -> service.situation(1L, participant));
    }

    @Test
    void la_situation_liste_les_demandes_dans_l_ordre_avec_leur_rang() {
        Utilisateur omar = utilisateur(8L, "Omar", Role.PARTICIPANT);
        Utilisateur lina = utilisateur(9L, "Lina", Role.PARTICIPANT);
        EntreeListeAttente a = entree(50L, participant, 1, StatutAttente.EN_ATTENTE);
        EntreeListeAttente b = entree(51L, omar, 2, StatutAttente.PROPOSEE);
        EntreeListeAttente c = entree(52L, lina, 1, StatutAttente.EN_ATTENTE);
        EntreeListeAttente d = entree(53L, omar, 1, StatutAttente.EXPIREE);
        when(attente.findByEvenementOrderByIdAsc(evenement)).thenReturn(List.of(a, b, c, d));
        when(attente.sommePlaces(evenement, StatutAttente.PROPOSEE)).thenReturn(2L);
        when(attente.countByEvenementAndStatut(evenement, StatutAttente.EN_ATTENTE)).thenReturn(2L);
        when(attente.countByEvenementAndStatut(evenement, StatutAttente.PROPOSEE)).thenReturn(1L);

        SituationAttente s = service.situation(1L, organisateur);

        assertEquals(2, s.placesRetenues());
        assertEquals(2, s.nbEnAttente());
        assertEquals(1, s.nbPropositions());
        assertEquals(60, s.delaiConfirmationMinutes());
        assertEquals(List.of(1, 0, 2, 0), s.demandes().stream().map(DemandeAttente::rang).toList());
        assertEquals(List.of(StatutAttente.EN_ATTENTE, StatutAttente.PROPOSEE, StatutAttente.EN_ATTENTE,
                StatutAttente.EXPIREE), s.demandes().stream().map(DemandeAttente::statut).toList());
        assertNull(s.demandes().get(0).dateProposition());
    }
}
