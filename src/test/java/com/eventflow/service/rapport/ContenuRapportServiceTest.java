package com.eventflow.service.rapport;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.StatutAttente;
import com.eventflow.domain.TypeRapport;
import com.eventflow.domain.Utilisateur;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EntreeListeAttenteRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import com.eventflow.service.SuiviEvenementService;
import java.time.LocalDate;
import java.util.List;
import org.junit.jupiter.api.Test;

class ContenuRapportServiceTest {

    private final EntreeListeAttenteRepository attente = mock(EntreeListeAttenteRepository.class);
    private final ContenuRapportService service = new ContenuRapportService(mock(SuiviEvenementService.class),
            mock(EvenementRepository.class), mock(ReservationRepository.class), mock(BilletRepository.class), attente);

    @Test
    void liste_attente_compte_les_demandes_reelles() {
        Utilisateur sara = new Utilisateur();
        sara.setId(4L);
        sara.setNom("Sara");
        Evenement e = new Evenement();
        e.setTitre("Forum");
        e.setOrganisateur(sara);
        when(attente.findByEvenementOrderByIdAsc(e)).thenReturn(
                List.of(demande(sara, StatutAttente.CONFIRMEE, 2), demande(sara, StatutAttente.EXPIREE, 1)));

        ContenuRapport c = service.pourEvenement(e, TypeRapport.LISTE_ATTENTE, sara);

        ContenuRapport.Fiche fiche = (ContenuRapport.Fiche) c.blocs().get(1);
        assertTrue(fiche.lignes().contains(new ContenuRapport.Ligne("Demandes au total", "2")));
        assertTrue(fiche.lignes().contains(new ContenuRapport.Ligne("Places attribuées", "2")));
        assertTrue(fiche.lignes().contains(new ContenuRapport.Ligne("Expirées", "1")));
    }

    @Test
    void rapport_global_vide_montre_des_zeros_par_jour() {
        ContenuRapport c = service.global(LocalDate.of(2026, 12, 1), LocalDate.of(2026, 12, 7));

        ContenuRapport.Graphique g = (ContenuRapport.Graphique) c.blocs().get(5);
        assertEquals(7, g.valeurs().size());
        assertTrue(g.valeurs().stream().allMatch(v -> v == 0));
    }

    private EntreeListeAttente demande(Utilisateur u, StatutAttente statut, int places) {
        EntreeListeAttente d = new EntreeListeAttente();
        d.setParticipant(u);
        d.setStatut(statut);
        d.setNombrePlaces(places);
        return d;
    }
}
