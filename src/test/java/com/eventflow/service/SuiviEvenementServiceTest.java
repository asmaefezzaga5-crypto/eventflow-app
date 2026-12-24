package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.HistoriqueValidation;
import com.eventflow.dto.PageReservationsEvenement;
import com.eventflow.dto.StatistiquesDetaillees;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;

@ExtendWith(MockitoExtension.class)
class SuiviEvenementServiceTest {

    @Mock private BilletRepository billets;
    @Mock private EvenementRepository evenements;
    @Mock private ReservationRepository reservations;

    private SuiviEvenementService service;
    private Utilisateur organisateur;
    private Utilisateur autreOrganisateur;
    private Utilisateur administrateur;
    private Utilisateur participant;
    private Evenement evenement;

    @BeforeEach
    void preparer() {
        service = new SuiviEvenementService(billets, evenements, reservations);

        organisateur = utilisateur(1L, "Orga", Role.ORGANISATEUR);
        autreOrganisateur = utilisateur(2L, "Autre", Role.ORGANISATEUR);
        administrateur = utilisateur(3L, "Admin", Role.ADMINISTRATEUR);
        participant = utilisateur(4L, "Sara", Role.PARTICIPANT);

        evenement = new Evenement();
        evenement.setId(10L);
        evenement.setOrganisateur(organisateur);
        evenement.setCapacite(50);
        evenement.setPlacesDisponibles(40);
        evenement.setDateFin(LocalDateTime.now().plusHours(2));
        lenient().when(evenements.findById(10L)).thenReturn(Optional.of(evenement));
    }

    private Utilisateur utilisateur(Long id, String nom, Role role) {
        Utilisateur u = new Utilisateur();
        u.setId(id);
        u.setNom(nom);
        u.setRole(role);
        return u;
    }

    private void compteurs(long valides, long utilises, long annules, long expires, long confirmees, long annulees) {
        when(billets.compter(evenement, StatutBillet.VALIDE)).thenReturn(valides);
        when(billets.compter(evenement, StatutBillet.UTILISE)).thenReturn(utilises);
        when(billets.compter(evenement, StatutBillet.ANNULE)).thenReturn(annules);
        when(billets.compter(evenement, StatutBillet.EXPIRE)).thenReturn(expires);
        when(reservations.countByEvenementAndStatut(evenement, StatutReservation.CONFIRMEE)).thenReturn(confirmees);
        when(reservations.countByEvenementAndStatut(evenement, StatutReservation.ANNULEE)).thenReturn(annulees);
        lenient().when(reservations.findByEvenementOrderByDateReservationAsc(evenement)).thenReturn(List.of());
        lenient().when(billets.findParEvenementEtStatut(evenement, StatutBillet.UTILISE)).thenReturn(List.of());
    }

    private Reservation reservation(long id, int places, StatutReservation statut, LocalDateTime date) {
        Reservation r = new Reservation();
        r.setId(id);
        r.setParticipant(participant);
        r.setEvenement(evenement);
        r.setNombrePlaces(places);
        r.setStatut(statut);
        r.setDateReservation(date);
        return r;
    }

    private Billet billet(long id, Reservation r, StatutBillet statut, LocalDateTime dateValidation) {
        Billet b = new Billet();
        b.setId(id);
        b.setReservation(r);
        b.setStatut(statut);
        b.setDateValidation(dateValidation);
        return b;
    }

    // ---- statistiques ----

    @Test
    void les_statistiques_reprennent_les_vraies_valeurs() {
        compteurs(6, 3, 1, 0, 4, 1);

        StatistiquesDetaillees s = service.statistiquesDetaillees(10L, organisateur);

        assertEquals(50, s.capacite());
        assertEquals(10, s.placesReservees());
        assertEquals(40, s.placesDisponibles());
        assertEquals(20.0, s.tauxRemplissage());
        assertEquals(4, s.reservationsConfirmees());
        assertEquals(1, s.reservationsAnnulees());
        assertEquals(6, s.billetsValides());
        assertEquals(3, s.billetsUtilises());
        assertEquals(1, s.billetsAnnules());
        assertEquals(33.3, s.tauxPresence()); // 3 scannes sur 9 billets non annules
    }

    @Test
    void pas_d_absents_tant_que_l_evenement_n_est_pas_termine() {
        compteurs(6, 3, 0, 0, 4, 0);

        StatistiquesDetaillees s = service.statistiquesDetaillees(10L, organisateur);

        assertFalse(s.evenementTermine());
        assertEquals(0, s.participantsAbsents());
    }

    @Test
    void les_absents_sont_les_billets_non_scannes_une_fois_l_evenement_termine() {
        evenement.setDateFin(LocalDateTime.now().minusHours(1));
        compteurs(2, 7, 1, 1, 4, 1);

        StatistiquesDetaillees s = service.statistiquesDetaillees(10L, organisateur);

        assertTrue(s.evenementTermine());
        assertEquals(3, s.participantsAbsents()); // 2 valides + 1 expire, les annules ne comptent pas
    }

    @Test
    void un_evenement_vide_ne_provoque_pas_de_division_par_zero() {
        evenement.setCapacite(0);
        evenement.setPlacesDisponibles(0);
        compteurs(0, 0, 0, 0, 0, 0);

        StatistiquesDetaillees s = service.statistiquesDetaillees(10L, organisateur);

        assertEquals(0.0, s.tauxRemplissage());
        assertEquals(0.0, s.tauxPresence());
    }

    @Test
    void les_courbes_regroupent_les_vraies_donnees_par_jour_et_par_heure() {
        compteurs(0, 3, 0, 0, 2, 0);
        Reservation r1 = reservation(1, 2, StatutReservation.CONFIRMEE, LocalDateTime.of(2026, 12, 1, 9, 0));
        Reservation r2 = reservation(2, 3, StatutReservation.ANNULEE, LocalDateTime.of(2026, 12, 1, 18, 30));
        Reservation r3 = reservation(3, 4, StatutReservation.CONFIRMEE, LocalDateTime.of(2026, 12, 3, 8, 0));
        when(reservations.findByEvenementOrderByDateReservationAsc(evenement)).thenReturn(List.of(r1, r2, r3));
        when(billets.findParEvenementEtStatut(evenement, StatutBillet.UTILISE)).thenReturn(List.of(
                billet(1, r1, StatutBillet.UTILISE, LocalDateTime.of(2026, 12, 20, 10, 5)),
                billet(2, r1, StatutBillet.UTILISE, LocalDateTime.of(2026, 12, 20, 10, 50)),
                billet(3, r3, StatutBillet.UTILISE, LocalDateTime.of(2026, 12, 20, 11, 10))));

        StatistiquesDetaillees s = service.statistiquesDetaillees(10L, organisateur);

        assertEquals(2, s.reservationsParJour().size());
        assertEquals(LocalDateTime.of(2026, 12, 1, 0, 0), s.reservationsParJour().get(0).instant());
        assertEquals(5, s.reservationsParJour().get(0).valeur());
        assertEquals(4, s.reservationsParJour().get(1).valeur());
        assertEquals(2, s.entreesParHeure().size());
        assertEquals(LocalDateTime.of(2026, 12, 20, 10, 0), s.entreesParHeure().get(0).instant());
        assertEquals(2, s.entreesParHeure().get(0).valeur());
        assertEquals(1, s.entreesParHeure().get(1).valeur());
    }

    @Test
    void l_administrateur_peut_lire_les_statistiques_agregees() {
        compteurs(0, 0, 0, 0, 0, 0);
        assertEquals(50, service.statistiquesDetaillees(10L, administrateur).capacite());
    }

    @Test
    void un_autre_organisateur_ou_un_participant_ne_lit_pas_les_statistiques() {
        assertThrows(ApiException.class, () -> service.statistiquesDetaillees(10L, autreOrganisateur));
        assertThrows(ApiException.class, () -> service.statistiquesDetaillees(10L, participant));
    }

    @Test
    void un_evenement_inconnu_est_introuvable() {
        assertThrows(ApiException.class, () -> service.statistiquesDetaillees(404L, organisateur));
    }

    // ---- participants ----

    @Test
    void la_liste_des_participants_expose_le_nom_les_statuts_et_aucun_code_qr() {
        Reservation r = reservation(1, 2, StatutReservation.CONFIRMEE, LocalDateTime.of(2026, 12, 1, 9, 0));
        Billet b1 = billet(11, r, StatutBillet.UTILISE, LocalDateTime.of(2026, 12, 20, 10, 5));
        Billet b2 = billet(12, r, StatutBillet.VALIDE, null);
        b1.setCodeQR("EF1.secret.signature");
        when(reservations.rechercherPourEvenement(eq(evenement), anyCollection(), eq(""), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(r), PageRequest.of(0, 20), 1));
        when(billets.findByReservation(r)).thenReturn(List.of(b2, b1));

        PageReservationsEvenement page = service.reservations(10L, null, null, 0, 20, organisateur);

        assertEquals(1, page.totalElements());
        assertEquals("Sara", page.contenu().get(0).participantNom());
        assertEquals(2, page.contenu().get(0).nombrePlaces());
        assertEquals(StatutReservation.CONFIRMEE, page.contenu().get(0).statut());
        assertEquals(List.of(11L, 12L), page.contenu().get(0).billets().stream().map(x -> x.id()).toList());
        assertEquals(StatutBillet.UTILISE, page.contenu().get(0).billets().get(0).statut());
        assertNull(page.contenu().get(0).billets().get(1).siege());
        // BilletResume n'a aucun champ codeQR : la signature ne peut pas fuiter par ce chemin.
        assertFalse(java.util.Arrays.stream(com.eventflow.dto.BilletResume.class.getRecordComponents())
                .anyMatch(c -> c.getName().toLowerCase().contains("code")));
    }

    @Test
    void le_filtre_de_statut_et_la_recherche_sont_transmis_au_depot() {
        when(reservations.rechercherPourEvenement(eq(evenement), anyCollection(), eq("sara"), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(), PageRequest.of(0, 20), 0));

        service.reservations(10L, "  sa%ra_ ", StatutReservation.ANNULEE, 0, 20, organisateur);

        ArgumentCaptor<java.util.Collection<StatutReservation>> statuts = ArgumentCaptor.forClass(java.util.Collection.class);
        verify(reservations).rechercherPourEvenement(eq(evenement), statuts.capture(), eq("sara"), any(Pageable.class));
        assertEquals(List.of(StatutReservation.ANNULEE), List.copyOf(statuts.getValue()));
    }

    @Test
    void la_pagination_est_bornee() {
        when(reservations.rechercherPourEvenement(eq(evenement), anyCollection(), eq(""), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(), PageRequest.of(0, 50), 0));

        service.reservations(10L, null, null, -3, 500, organisateur);

        ArgumentCaptor<Pageable> pageable = ArgumentCaptor.forClass(Pageable.class);
        verify(reservations).rechercherPourEvenement(eq(evenement), anyCollection(), eq(""), pageable.capture());
        assertEquals(0, pageable.getValue().getPageNumber());
        assertEquals(50, pageable.getValue().getPageSize());
    }

    @Test
    void seul_le_proprietaire_consulte_les_participants() {
        assertThrows(ApiException.class, () -> service.reservations(10L, null, null, 0, 20, autreOrganisateur));
        assertThrows(ApiException.class, () -> service.reservations(10L, null, null, 0, 20, participant));
        // l'administrateur n'a pas acces aux donnees personnelles des participants
        assertThrows(ApiException.class, () -> service.reservations(10L, null, null, 0, 20, administrateur));
        verify(reservations, never()).rechercherPourEvenement(any(), any(), any(), any());
    }

    // ---- historique ----

    @Test
    void l_historique_liste_les_entrees_validees_et_borne_la_limite() {
        Reservation r = reservation(1, 1, StatutReservation.CONFIRMEE, LocalDateTime.of(2026, 12, 1, 9, 0));
        Billet b = billet(11, r, StatutBillet.UTILISE, LocalDateTime.of(2026, 12, 20, 10, 5));
        when(billets.recentsParEvenementEtStatut(eq(evenement), eq(StatutBillet.UTILISE), any(Pageable.class)))
                .thenReturn(List.of(b));

        List<HistoriqueValidation> h = service.historique(10L, 9999, organisateur);

        assertEquals(1, h.size());
        assertEquals("Sara", h.get(0).participantNom());
        assertEquals(LocalDateTime.of(2026, 12, 20, 10, 5), h.get(0).dateValidation());
        ArgumentCaptor<Pageable> pageable = ArgumentCaptor.forClass(Pageable.class);
        verify(billets).recentsParEvenementEtStatut(eq(evenement), eq(StatutBillet.UTILISE), pageable.capture());
        assertEquals(200, pageable.getValue().getPageSize());
    }

    @Test
    void l_historique_est_reserve_au_proprietaire() {
        assertThrows(ApiException.class, () -> service.historique(10L, 50, autreOrganisateur));
        assertThrows(ApiException.class, () -> service.historique(10L, 50, administrateur));
    }
}
