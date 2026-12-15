package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.verify;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class RappelServiceTest {

    @Mock
    private ReservationRepository reservations;
    @Mock
    private NotificationService notifications;

    @Test
    void les_rappels_sont_envoyes_une_seule_fois() {
        Utilisateur participant = new Utilisateur();
        participant.setId(2L);
        Evenement evenement = new Evenement();
        evenement.setTitre("Conference IA");
        evenement.setDateDebut(LocalDateTime.now().plusHours(20));
        Reservation reservation = new Reservation();
        reservation.setParticipant(participant);
        reservation.setEvenement(evenement);
        lenient().when(reservations.aRappeler(eq(StatutReservation.CONFIRMEE), any(), any()))
                .thenReturn(List.of(reservation));

        RappelService service = new RappelService(reservations, notifications);
        int envoyes = service.envoyerRappels();

        assertEquals(1, envoyes);
        assertTrue(reservation.isRappelEnvoye());
        verify(notifications).notifier(eq(participant), eq(TypeNotification.RAPPEL), anyString(), anyString());
    }
}
