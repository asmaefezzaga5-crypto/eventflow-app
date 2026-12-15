package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.EntreeListeAttenteRepository;
import com.eventflow.repository.EvenementRepository;
import java.time.LocalDateTime;
import java.util.Optional;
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
    private ReservationService reservationService;
    @Mock
    private NotificationService notifications;

    private ListeAttenteService service;
    private Utilisateur participant;
    private Evenement evenement;

    @BeforeEach
    void preparer() {
        service = new ListeAttenteService(attente, evenements, reservationService, notifications);

        participant = new Utilisateur();
        participant.setId(7L);
        participant.setRole(Role.PARTICIPANT);

        evenement = new Evenement();
        evenement.setId(1L);
        evenement.setTitre("Conference IA");
        evenement.setStatut(StatutEvenement.APPROUVE);
        evenement.setCapacite(10);
        evenement.setPlacesDisponibles(0);
        evenement.setDateDebut(LocalDateTime.now().plusDays(5));

        lenient().when(evenements.findByIdForUpdate(1L)).thenReturn(Optional.of(evenement));
        lenient().when(attente.save(any(EntreeListeAttente.class))).thenAnswer(inv -> {
            EntreeListeAttente a = inv.getArgument(0);
            a.setId(50L);
            return a;
        });
    }

    private EntreeListeAttente entree(int nombrePlaces) {
        EntreeListeAttente e = new EntreeListeAttente();
        e.setId(50L);
        e.setParticipant(participant);
        e.setEvenement(evenement);
        e.setNombrePlaces(nombrePlaces);
        return e;
    }

    @Test
    void on_rejoint_la_liste_quand_l_evenement_est_complet() {
        EntreeListeAttente e = service.rejoindre(1L, 2, participant);

        assertEquals(2, e.getNombrePlaces());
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
        lenient().when(attente.existsByParticipantAndEvenement(participant, evenement)).thenReturn(true);
        assertThrows(ApiException.class, () -> service.rejoindre(1L, 1, participant));
    }

    @Test
    void le_premier_de_la_liste_est_promu_quand_une_place_se_libere() {
        evenement.setPlacesDisponibles(3);
        EntreeListeAttente tete = entree(2);
        lenient().when(attente.findFirstByEvenementOrderByIdAsc(evenement))
                .thenReturn(Optional.of(tete), Optional.empty());

        int promus = service.promouvoir(1L);

        assertEquals(1, promus);
        verify(reservationService).creerReservationConfirmee(evenement, 2, participant);
        verify(attente).delete(tete);
        verify(notifications).notifier(eq(participant), eq(TypeNotification.PLACE_LIBEREE), anyString(), anyString());
    }

    @Test
    void la_file_attend_si_le_premier_demande_plus_de_places_que_disponible() {
        evenement.setPlacesDisponibles(1);
        lenient().when(attente.findFirstByEvenementOrderByIdAsc(evenement)).thenReturn(Optional.of(entree(2)));

        int promus = service.promouvoir(1L);

        assertEquals(0, promus);
        verify(reservationService, never()).creerReservationConfirmee(any(), anyInt(), any());
    }

    @Test
    void aucune_promotion_pour_un_evenement_non_approuve() {
        evenement.setStatut(StatutEvenement.ANNULE);
        evenement.setPlacesDisponibles(5);
        assertEquals(0, service.promouvoir(1L));
        verify(reservationService, never()).creerReservationConfirmee(any(), anyInt(), any());
    }
}
