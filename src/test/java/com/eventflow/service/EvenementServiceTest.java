package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;

import com.eventflow.domain.Categorie;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.EvenementInput;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.CategorieRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;

@ExtendWith(MockitoExtension.class)
class EvenementServiceTest {

    @Mock
    private EvenementRepository evenements;

    @Mock
    private CategorieRepository categories;

    @Mock
    private ReservationRepository reservations;

    @Mock
    private ApplicationEventPublisher publisher;

    private EvenementService service;
    private Utilisateur organisateur;

    @BeforeEach
    void preparer() {
        service = new EvenementService(evenements, categories, reservations, publisher);
        organisateur = new Utilisateur();
        organisateur.setId(1L);
        organisateur.setRole(Role.ORGANISATEUR);

        Categorie categorie = new Categorie("Universitaire", "test");
        categorie.setId(10L);
        lenient().when(categories.findById(10L)).thenReturn(Optional.of(categorie));
        lenient().when(evenements.save(any(Evenement.class))).thenAnswer(inv -> inv.getArgument(0));
    }

    private EvenementInput saisie(int capacite, LocalDateTime debut, LocalDateTime fin) {
        return new EvenementInput("Conference IA", "Description", 10L, debut.toString(), fin.toString(),
                "FST Tetouan", "Tetouan", 35.57, -5.37, capacite, null, false);
    }

    @Test
    void un_nouvel_evenement_est_en_attente_avec_toutes_ses_places() {
        LocalDateTime debut = LocalDateTime.now().plusDays(10);
        Evenement e = service.creer(saisie(100, debut, debut.plusHours(3)), organisateur);

        assertEquals(StatutEvenement.EN_ATTENTE, e.getStatut());
        assertEquals(100, e.getCapacite());
        assertEquals(100, e.getPlacesDisponibles());
        assertEquals(organisateur, e.getOrganisateur());
    }

    @Test
    void la_date_de_fin_doit_suivre_la_date_de_debut() {
        LocalDateTime debut = LocalDateTime.now().plusDays(10);
        assertThrows(ApiException.class,
                () -> service.creer(saisie(50, debut, debut.minusHours(1)), organisateur));
    }

    @Test
    void la_capacite_ne_peut_pas_descendre_sous_les_places_reservees() {
        Evenement existant = new Evenement();
        existant.setId(5L);
        existant.setOrganisateur(organisateur);
        existant.setStatut(StatutEvenement.APPROUVE);
        existant.setCapacite(100);
        existant.setPlacesDisponibles(40); // 60 places deja reservees
        lenient().when(evenements.findById(5L)).thenReturn(Optional.of(existant));

        LocalDateTime debut = LocalDateTime.now().plusDays(10);
        assertThrows(ApiException.class,
                () -> service.modifier(5L, saisie(50, debut, debut.plusHours(2)), organisateur));
    }

    @Test
    void seul_le_proprietaire_peut_annuler_l_evenement() {
        Utilisateur autre = new Utilisateur();
        autre.setId(2L);
        autre.setRole(Role.ORGANISATEUR);

        Evenement existant = new Evenement();
        existant.setId(6L);
        existant.setOrganisateur(organisateur);
        existant.setStatut(StatutEvenement.APPROUVE);
        lenient().when(evenements.findById(6L)).thenReturn(Optional.of(existant));

        assertThrows(ApiException.class, () -> service.annuler(6L, autre));
        assertEquals(StatutEvenement.ANNULE, service.annuler(6L, organisateur).getStatut());
    }

    @Test
    void annuler_un_evenement_declenche_la_cascade_d_annulation() {
        Evenement existant = new Evenement();
        existant.setId(8L);
        existant.setOrganisateur(organisateur);
        existant.setStatut(StatutEvenement.APPROUVE);
        lenient().when(evenements.findById(8L)).thenReturn(Optional.of(existant));

        service.annuler(8L, organisateur);

        org.mockito.Mockito.verify(publisher).publishEvent(any(com.eventflow.event.EvenementAnnuleEvent.class));
    }

    @Test
    void un_evenement_avec_reservations_ne_peut_pas_etre_supprime() {
        Evenement existant = new Evenement();
        existant.setId(9L);
        existant.setOrganisateur(organisateur);
        lenient().when(evenements.findById(9L)).thenReturn(Optional.of(existant));
        lenient().when(reservations.existsByEvenement(existant)).thenReturn(true);

        assertThrows(ApiException.class, () -> service.supprimer(9L, organisateur));
    }

    @Test
    void augmenter_la_capacite_fait_avancer_la_liste_d_attente() {
        Evenement existant = new Evenement();
        existant.setId(12L);
        existant.setOrganisateur(organisateur);
        existant.setStatut(StatutEvenement.APPROUVE);
        existant.setCapacite(10);
        existant.setPlacesDisponibles(0);
        lenient().when(evenements.findById(12L)).thenReturn(Optional.of(existant));

        LocalDateTime debut = LocalDateTime.now().plusDays(10);
        Evenement modifie = service.modifier(12L, saisie(15, debut, debut.plusHours(2)), organisateur);

        assertEquals(5, modifie.getPlacesDisponibles());
        org.mockito.Mockito.verify(publisher).publishEvent(any(com.eventflow.event.PlacesLibereesEvent.class));
    }
}
