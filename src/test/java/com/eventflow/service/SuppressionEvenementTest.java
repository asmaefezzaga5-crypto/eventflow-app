package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.PlanSalle;
import com.eventflow.domain.Role;
import com.eventflow.domain.Siege;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.CategorieRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.PlanSalleRepository;
import com.eventflow.repository.ReservationRepository;
import com.eventflow.repository.SiegeRepository;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InOrder;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;

/** Modification et suppression d'evenement : proprietaire uniquement, pas de suppression silencieuse. */
@ExtendWith(MockitoExtension.class)
class SuppressionEvenementTest {

    @Mock private EvenementRepository evenements;
    @Mock private CategorieRepository categories;
    @Mock private ReservationRepository reservations;
    @Mock private ApplicationEventPublisher publisher;
    @Mock private PlanSalleService planSalles;

    private EvenementService service;
    private Utilisateur organisateur;
    private Utilisateur intrus;
    private Utilisateur administrateur;
    private Evenement evenement;

    @BeforeEach
    void preparer() {
        service = new EvenementService(evenements, categories, reservations, publisher, planSalles);
        organisateur = utilisateur(1L, Role.ORGANISATEUR);
        intrus = utilisateur(2L, Role.ORGANISATEUR);
        administrateur = utilisateur(3L, Role.ADMINISTRATEUR);

        evenement = new Evenement();
        evenement.setId(10L);
        evenement.setOrganisateur(organisateur);
        evenement.setStatut(StatutEvenement.APPROUVE);
        lenient().when(evenements.findById(10L)).thenReturn(Optional.of(evenement));
    }

    private Utilisateur utilisateur(Long id, Role role) {
        Utilisateur u = new Utilisateur();
        u.setId(id);
        u.setRole(role);
        return u;
    }

    @Test
    void le_proprietaire_supprime_un_evenement_sans_reservation() {
        when(reservations.existsByEvenement(evenement)).thenReturn(false);

        assertTrue(service.supprimer(10L, organisateur));

        verify(evenements).delete(evenement);
        verify(planSalles, never()).supprimerPlanDe(any());
    }

    @Test
    void un_evenement_a_places_numerotees_supprime_d_abord_son_plan_de_salle() {
        evenement.setPlacesNumerotees(true);
        when(reservations.existsByEvenement(evenement)).thenReturn(false);

        service.supprimer(10L, organisateur);

        InOrder ordre = inOrder(planSalles, evenements);
        ordre.verify(planSalles).supprimerPlanDe(10L);
        ordre.verify(evenements).delete(evenement);
    }

    @Test
    void un_evenement_deja_reserve_n_est_jamais_supprime() {
        when(reservations.existsByEvenement(evenement)).thenReturn(true);

        assertThrows(ApiException.class, () -> service.supprimer(10L, organisateur));

        verify(evenements, never()).delete(any(Evenement.class));
        verify(planSalles, never()).supprimerPlanDe(any());
    }

    @Test
    void un_autre_organisateur_ou_un_administrateur_ne_supprime_pas() {
        assertThrows(ApiException.class, () -> service.supprimer(10L, intrus));
        assertThrows(ApiException.class, () -> service.supprimer(10L, administrateur));
        verify(evenements, never()).delete(any(Evenement.class));
    }

    @Test
    void un_autre_organisateur_ou_un_administrateur_ne_modifie_pas() {
        // le controle de propriete passe avant toute lecture des champs : l'input n'est jamais utilise
        assertThrows(ApiException.class, () -> service.modifier(10L, null, intrus));
        assertThrows(ApiException.class, () -> service.modifier(10L, null, administrateur));
        verify(evenements, never()).save(any(Evenement.class));
    }

    @Test
    void un_evenement_annule_ne_peut_plus_etre_modifie() {
        evenement.setStatut(StatutEvenement.ANNULE);
        assertThrows(ApiException.class, () -> service.modifier(10L, null, organisateur));
    }

    @Test
    void la_suppression_du_plan_retire_les_sieges_puis_le_plan() {
        PlanSalleRepository plans = mock(PlanSalleRepository.class);
        SiegeRepository sieges = mock(SiegeRepository.class);
        PlanSalleService reel = new PlanSalleService(plans, sieges);
        PlanSalle plan = mock(PlanSalle.class);
        List<Siege> liste = List.of(mock(Siege.class), mock(Siege.class));
        when(plans.findByEvenementId(10L)).thenReturn(Optional.of(plan));
        when(sieges.findByPlanOrderByRangeeAscNumeroAsc(plan)).thenReturn(liste);

        reel.supprimerPlanDe(10L);

        InOrder ordre = inOrder(sieges, plans);
        ordre.verify(sieges).deleteAll(liste);
        ordre.verify(plans).delete(plan);
    }
}
