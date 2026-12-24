package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.verify;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.PlanSalle;
import com.eventflow.domain.Siege;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.PlanSalleRepository;
import com.eventflow.repository.SiegeRepository;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class PlanSalleServiceTest {

    @Mock
    private PlanSalleRepository plans;
    @Mock
    private SiegeRepository sieges;

    private PlanSalleService service;
    private Evenement evenement;
    private PlanSalle plan;

    @BeforeEach
    void preparer() {
        service = new PlanSalleService(plans, sieges);
        evenement = new Evenement();
        evenement.setId(1L);
        plan = new PlanSalle();
        plan.setId(5L);
        plan.setEvenement(evenement);
        lenient().when(plans.save(any(PlanSalle.class))).thenAnswer(inv -> inv.getArgument(0));
    }

    private Siege siege(long id, String rangee, int numero, boolean occupe) {
        Siege s = new Siege();
        s.setId(id);
        s.setPlan(plan);
        s.setRangee(rangee);
        s.setNumero(numero);
        s.setOccupe(occupe);
        return s;
    }

    @Test
    @SuppressWarnings("unchecked")
    void le_plan_genere_un_siege_par_rangee_et_colonne() {
        service.creerPlan(evenement, 3, 4);

        ArgumentCaptor<List<Siege>> captor = ArgumentCaptor.forClass(List.class);
        verify(sieges).saveAll(captor.capture());
        List<Siege> liste = captor.getValue();
        assertEquals(12, liste.size());
        assertEquals("A1", liste.get(0).libelle());
        assertEquals("C4", liste.get(11).libelle());
    }

    @Test
    void les_dimensions_du_plan_sont_limitees() {
        assertThrows(ApiException.class, () -> service.creerPlan(evenement, 0, 5));
        assertThrows(ApiException.class, () -> service.creerPlan(evenement, 27, 5));
        assertThrows(ApiException.class, () -> service.creerPlan(evenement, 5, 41));
    }

    @Test
    void un_choix_valide_retourne_les_sieges_dans_l_ordre() {
        Siege a1 = siege(1, "A", 1, false);
        Siege a2 = siege(2, "A", 2, false);
        lenient().when(sieges.findAllById(any())).thenReturn(List.of(a1, a2));

        assertEquals(List.of(a2, a1), service.verifierChoix(evenement, List.of(2L, 1L), 2));
    }

    @Test
    void un_siege_deja_pris_est_refuse() {
        lenient().when(sieges.findAllById(any())).thenReturn(List.of(siege(1, "A", 1, true)));
        ApiException e = assertThrows(ApiException.class, () -> service.verifierChoix(evenement, List.of(1L), 1));
        assertTrue(e.getMessage().contains("A1"));
    }

    @Test
    void le_nombre_de_sieges_doit_correspondre_aux_places() {
        assertThrows(ApiException.class, () -> service.verifierChoix(evenement, List.of(1L), 2));
        assertThrows(ApiException.class, () -> service.verifierChoix(evenement, List.of(1L, 1L), 2));
    }

    @Test
    void un_siege_d_un_autre_evenement_est_refuse() {
        Evenement autre = new Evenement();
        autre.setId(99L);
        PlanSalle autrePlan = new PlanSalle();
        autrePlan.setEvenement(autre);
        Siege etranger = siege(7, "A", 1, false);
        etranger.setPlan(autrePlan);
        lenient().when(sieges.findAllById(any())).thenReturn(List.of(etranger));

        assertThrows(ApiException.class, () -> service.verifierChoix(evenement, List.of(7L), 1));
    }

    @Test
    void les_premiers_sieges_libres_sont_attribues_et_le_manque_est_signale() {
        Siege a1 = siege(1, "A", 1, false);
        Siege a2 = siege(2, "A", 2, false);
        lenient().when(plans.findByEvenementId(1L)).thenReturn(Optional.of(plan));
        lenient().when(sieges.findByPlanAndOccupeFalseOrderByRangeeAscNumeroAsc(plan)).thenReturn(List.of(a1, a2));

        assertEquals(List.of(a1), service.premiersLibres(evenement, 1));
        assertThrows(ApiException.class, () -> service.premiersLibres(evenement, 3));
    }

    @Test
    void occuper_et_liberer_changent_l_etat_des_sieges() {
        Siege a1 = siege(1, "A", 1, false);
        service.occuper(List.of(a1));
        assertTrue(a1.isOccupe());
        service.liberer(List.of(a1));
        assertEquals(false, a1.isOccupe());
    }
}
