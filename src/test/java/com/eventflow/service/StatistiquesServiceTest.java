package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.StatistiquesEvenement;
import com.eventflow.dto.TableauDeBord;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EntreeListeAttenteRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class StatistiquesServiceTest {

    @Mock
    private BilletRepository billets;
    @Mock
    private EntreeListeAttenteRepository attente;
    @Mock
    private EvenementRepository evenements;
    @Mock
    private ReservationRepository reservations;

    private StatistiquesService service;
    private Utilisateur organisateur;
    private Evenement evenement;

    @BeforeEach
    void preparer() {
        service = new StatistiquesService(billets, attente, evenements, reservations);

        organisateur = new Utilisateur();
        organisateur.setId(1L);
        organisateur.setRole(Role.ORGANISATEUR);

        evenement = new Evenement();
        evenement.setId(10L);
        evenement.setOrganisateur(organisateur);
        evenement.setCapacite(100);
        evenement.setPlacesDisponibles(60);

        lenient().when(evenements.findById(10L)).thenReturn(Optional.of(evenement));
        lenient().when(billets.compter(evenement, StatutBillet.UTILISE)).thenReturn(10L);
        // ADAPTE : seules les demandes ouvertes (EN_ATTENTE ou PROPOSEE) comptent, l'historique est conserve
        lenient().when(attente.countByEvenementAndStatutIn(eq(evenement), anyCollection())).thenReturn(3L);
    }

    @Test
    void les_statistiques_sont_calculees_correctement() {
        StatistiquesEvenement s = service.statistiques(10L, organisateur);

        assertEquals(100, s.capacite());
        assertEquals(40, s.nbInscrits());
        assertEquals(10, s.nbPresents());
        assertEquals(60, s.placesRestantes());
        assertEquals(40.0, s.tauxRemplissage(), 0.001);
        assertEquals(25.0, s.tauxParticipation(), 0.001);
        assertEquals(3, s.nbListeAttente());
    }

    @Test
    void un_evenement_sans_inscrit_donne_un_taux_nul() {
        evenement.setPlacesDisponibles(100);
        lenient().when(billets.compter(evenement, StatutBillet.UTILISE)).thenReturn(0L);

        StatistiquesEvenement s = service.statistiques(10L, organisateur);

        assertEquals(0, s.nbInscrits());
        assertEquals(0.0, s.tauxParticipation(), 0.001);
    }

    @Test
    void un_autre_organisateur_n_a_pas_acces_aux_statistiques() {
        Utilisateur autre = new Utilisateur();
        autre.setId(99L);
        autre.setRole(Role.ORGANISATEUR);
        assertThrows(ApiException.class, () -> service.statistiques(10L, autre));
    }

    @Test
    void le_tableau_de_bord_additionne_les_evenements_de_l_organisateur() {
        lenient().when(evenements.findByOrganisateurOrderByDateDebutAsc(organisateur)).thenReturn(List.of(evenement));

        TableauDeBord t = service.tableauDeBord(organisateur);

        assertEquals(1, t.nbEvenements());
        assertEquals(40, t.totalInscrits());
        assertEquals(10, t.totalPresents());
        assertEquals(25.0, t.tauxParticipation(), 0.001);
        assertEquals(3, t.totalListeAttente());
    }
}
