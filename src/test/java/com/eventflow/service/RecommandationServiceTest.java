package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

import com.eventflow.domain.Categorie;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Favori;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.FavoriRepository;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.jpa.domain.Specification;

@ExtendWith(MockitoExtension.class)
@SuppressWarnings("unchecked")
class RecommandationServiceTest {

    @Mock
    private EvenementRepository evenements;

    @Mock
    private ReservationRepository reservations;

    @Mock
    private FavoriRepository favoris;

    private RecommandationService service;
    private Utilisateur utilisateur;

    @BeforeEach
    void preparer() {
        service = new RecommandationService(evenements, reservations, favoris);
        utilisateur = new Utilisateur();
        utilisateur.setId(1L);
    }

    private Categorie categorie(long id, String nom) {
        Categorie c = new Categorie();
        c.setId(id);
        c.setNom(nom);
        return c;
    }

    private Evenement evenement(long id, String titre, Categorie c, String ville, int jours, int places) {
        Evenement e = new Evenement();
        e.setId(id);
        e.setTitre(titre);
        e.setCategorie(c);
        e.setVille(ville);
        e.setDateDebut(LocalDateTime.now().plusDays(jours));
        e.setPlacesDisponibles(places);
        return e;
    }

    private void donnees(List<Evenement> candidats) {
        when(evenements.findAll(any(Specification.class))).thenReturn(candidats);
        when(reservations.findByParticipantOrderByDateReservationDesc(utilisateur)).thenReturn(List.of());
        when(favoris.findByUtilisateurOrderByDateAjoutDesc(utilisateur)).thenReturn(List.of());
    }

    @Test
    void normaliser_retire_accents_et_majuscules() {
        assertEquals("tetouan", RecommandationService.normaliser("  Tétouan "));
        assertEquals("", RecommandationService.normaliser(null));
    }

    @Test
    void la_categorie_correspondant_aux_centres_d_interet_passe_en_premier() {
        utilisateur.setCentresInteretCsv("Musique");
        Evenement sport = evenement(1, "Tournoi", categorie(1, "Sport"), "Rabat", 1, 10);
        Evenement concert = evenement(2, "Concert", categorie(2, "Musique"), "Rabat", 5, 10);
        donnees(List.of(sport, concert));

        List<Evenement> r = service.recommander(utilisateur, 10);

        assertEquals(2L, r.get(0).getId());
        assertEquals(1L, r.get(1).getId());
    }

    @Test
    void sans_signal_les_evenements_sont_tries_par_date() {
        Evenement tard = evenement(1, "A", categorie(1, "Sport"), null, 9, 10);
        Evenement tot = evenement(2, "B", categorie(2, "Art"), null, 2, 10);
        donnees(List.of(tard, tot));

        List<Evenement> r = service.recommander(utilisateur, 10);

        assertEquals(2L, r.get(0).getId());
    }

    @Test
    void exclut_les_evenements_deja_reserves_et_complets() {
        Evenement reserve = evenement(1, "Reserve", categorie(1, "Sport"), null, 1, 10);
        Evenement complet = evenement(2, "Complet", categorie(1, "Sport"), null, 2, 0);
        Evenement libre = evenement(3, "Libre", categorie(1, "Sport"), null, 3, 10);
        Reservation r = new Reservation();
        r.setEvenement(reserve);
        r.setParticipant(utilisateur);
        r.setStatut(StatutReservation.CONFIRMEE);
        when(evenements.findAll(any(Specification.class))).thenReturn(List.of(reserve, complet, libre));
        when(reservations.findByParticipantOrderByDateReservationDesc(utilisateur)).thenReturn(List.of(r));
        when(favoris.findByUtilisateurOrderByDateAjoutDesc(utilisateur)).thenReturn(List.of());

        List<Evenement> resultat = service.recommander(utilisateur, 10);

        assertEquals(1, resultat.size());
        assertEquals(3L, resultat.get(0).getId());
    }

    @Test
    void la_limite_est_respectee() {
        donnees(List.of(
                evenement(1, "A", null, null, 1, 5),
                evenement(2, "B", null, null, 2, 5),
                evenement(3, "C", null, null, 3, 5)));

        assertEquals(2, service.recommander(utilisateur, 2).size());
    }

    @Test
    void les_categories_des_favoris_donnent_des_points() {
        Categorie art = categorie(7, "Art");
        Evenement e = evenement(1, "Expo", art, null, 1, 5);

        assertEquals(RecommandationService.POINTS_FAVORIS,
                RecommandationService.score(e, List.of(), "", Set.of(7L)));
        assertEquals(0, RecommandationService.score(e, List.of(), "", Set.of()));
    }

    @Test
    void la_ville_et_le_texte_donnent_des_points() {
        Evenement e = evenement(1, "Festival de jazz", null, "Tétouan", 1, 5);

        int points = RecommandationService.score(e, List.of("jazz"), "tetouan", Set.of());

        assertEquals(RecommandationService.POINTS_TEXTE + RecommandationService.POINTS_VILLE, points);
        assertFalse(points == 0);
        assertTrue(points > 0);
    }

    @Test
    void un_favori_sans_categorie_est_ignore() {
        Evenement sansCategorie = evenement(1, "X", null, null, 1, 5);
        Favori f = new Favori();
        f.setEvenement(sansCategorie);
        when(evenements.findAll(any(Specification.class))).thenReturn(List.of());
        when(reservations.findByParticipantOrderByDateReservationDesc(utilisateur)).thenReturn(List.of());
        when(favoris.findByUtilisateurOrderByDateAjoutDesc(utilisateur)).thenReturn(List.of(f));

        assertTrue(service.recommander(utilisateur, 5).isEmpty());
    }
}
