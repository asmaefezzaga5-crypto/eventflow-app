package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.Role;
import com.eventflow.domain.Siege;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import com.eventflow.event.PlacesLibereesEvent;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import org.mockito.ArgumentCaptor;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.context.ApplicationEventPublisher;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InOrder;
import org.mockito.Mock;
import org.mockito.Mockito;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class ReservationServiceTest {

    @Mock
    private EvenementRepository evenements;
    @Mock
    private ReservationRepository reservations;
    @Mock
    private BilletRepository billets;
    @Mock
    private NotificationService notifications;
    @Mock
    private ApplicationEventPublisher publisher;
    @Mock
    private PlanSalleService planSalles;

    private ReservationService service;
    private Utilisateur participant;
    private Evenement evenement;

    @BeforeEach
    void preparer() {
        QrCodeService qr = new QrCodeService("MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY=");
        service = new ReservationService(evenements, reservations, billets, qr, notifications, publisher, planSalles);

        participant = new Utilisateur();
        participant.setId(7L);
        participant.setRole(Role.PARTICIPANT);

        evenement = new Evenement();
        evenement.setId(1L);
        evenement.setStatut(StatutEvenement.APPROUVE);
        evenement.setCapacite(10);
        evenement.setPlacesDisponibles(10);
        evenement.setDateDebut(LocalDateTime.now().plusDays(5));
        evenement.setDateFin(LocalDateTime.now().plusDays(5).plusHours(2));

        lenient().when(evenements.findByIdForUpdate(1L)).thenReturn(Optional.of(evenement));
        lenient().when(evenements.save(any(Evenement.class))).thenAnswer(inv -> inv.getArgument(0));
        lenient().when(reservations.save(any(Reservation.class))).thenAnswer(inv -> inv.getArgument(0));
        lenient().when(billets.save(any(Billet.class))).thenAnswer(inv -> inv.getArgument(0));
    }

    @Test
    void une_reservation_decremente_les_places_et_genere_un_billet_par_place() {
        Reservation r = service.reserver(1L, 3, participant);

        assertEquals(StatutReservation.CONFIRMEE, r.getStatut());
        assertEquals(7, evenement.getPlacesDisponibles());
        verify(billets, times(3)).save(any(Billet.class));
        verify(notifications).notifier(any(), any(), any(), any());
    }

    @Test
    void les_sieges_choisis_sont_attribues_aux_billets_et_marques_occupes() {
        evenement.setPlacesNumerotees(true);
        Siege a1 = new Siege();
        a1.setId(1L);
        Siege a2 = new Siege();
        a2.setId(2L);
        lenient().when(planSalles.verifierChoix(evenement, List.of(1L, 2L), 2)).thenReturn(List.of(a1, a2));

        service.reserver(1L, 2, List.of(1L, 2L), participant);

        ArgumentCaptor<Billet> billetsSauves = ArgumentCaptor.forClass(Billet.class);
        verify(billets, times(2)).save(billetsSauves.capture());
        assertEquals(a1, billetsSauves.getAllValues().get(0).getSiege());
        assertEquals(a2, billetsSauves.getAllValues().get(1).getSiege());
        verify(planSalles).occuper(List.of(a1, a2));
        assertEquals(8, evenement.getPlacesDisponibles());
    }

    @Test
    void sans_choix_les_premiers_sieges_libres_sont_attribues() {
        evenement.setPlacesNumerotees(true);
        Siege a1 = new Siege();
        lenient().when(planSalles.premiersLibres(evenement, 1)).thenReturn(List.of(a1));

        service.reserver(1L, 1, participant);

        verify(planSalles).occuper(List.of(a1));
    }

    @Test
    void choisir_des_sieges_sur_un_evenement_non_numerote_est_refuse() {
        assertThrows(ApiException.class, () -> service.reserver(1L, 1, List.of(5L), participant));
    }

    @Test
    void l_annulation_libere_aussi_les_sieges() {
        evenement.setPlacesDisponibles(8);
        Reservation reservation = new Reservation();
        reservation.setId(30L);
        reservation.setParticipant(participant);
        reservation.setEvenement(evenement);
        reservation.setNombrePlaces(2);
        Siege a1 = new Siege();
        Billet b1 = new Billet();
        b1.setSiege(a1);
        Billet b2 = new Billet();
        lenient().when(reservations.findById(30L)).thenReturn(Optional.of(reservation));
        lenient().when(billets.findByReservation(reservation)).thenReturn(List.of(b1, b2));

        service.annuler(30L, participant);

        verify(planSalles).liberer(List.of(a1));
    }

    @Test
    void un_evenement_complet_refuse_la_reservation() {
        evenement.setPlacesDisponibles(0);
        ApiException e = assertThrows(ApiException.class, () -> service.reserver(1L, 1, participant));
        assertTrue(e.getMessage().toLowerCase().contains("complet"));
    }

    @Test
    void des_places_insuffisantes_refusent_la_reservation_sans_rien_modifier() {
        evenement.setPlacesDisponibles(2);
        ApiException e = assertThrows(ApiException.class, () -> service.reserver(1L, 5, participant));
        assertTrue(e.getMessage().toLowerCase().contains("insuffisantes"));
        assertEquals(2, evenement.getPlacesDisponibles());
        verify(billets, never()).save(any(Billet.class));
    }

    @Test
    void un_evenement_non_approuve_n_est_pas_reservable() {
        evenement.setStatut(StatutEvenement.EN_ATTENTE);
        assertThrows(ApiException.class, () -> service.reserver(1L, 1, participant));
    }

    @Test
    void le_nombre_de_places_doit_etre_valide() {
        assertThrows(ApiException.class, () -> service.reserver(1L, 0, participant));
        assertThrows(ApiException.class,
                () -> service.reserver(1L, ReservationService.PLACES_MAX_PAR_RESERVATION + 1, participant));
    }

    @Test
    void l_annulation_libere_les_places_et_annule_les_billets() {
        evenement.setPlacesDisponibles(7);
        Reservation reservation = new Reservation();
        reservation.setId(20L);
        reservation.setParticipant(participant);
        reservation.setEvenement(evenement);
        reservation.setNombrePlaces(3);
        Billet b1 = new Billet();
        Billet b2 = new Billet();
        lenient().when(reservations.findById(20L)).thenReturn(Optional.of(reservation));
        lenient().when(billets.findByReservation(reservation)).thenReturn(List.of(b1, b2));

        Reservation annulee = service.annuler(20L, participant);

        assertEquals(StatutReservation.ANNULEE, annulee.getStatut());
        assertEquals(10, evenement.getPlacesDisponibles());
        assertEquals(StatutBillet.ANNULE, b1.getStatut());
        assertEquals(StatutBillet.ANNULE, b2.getStatut());
        verify(publisher).publishEvent(any(PlacesLibereesEvent.class));
    }

    @Test
    void on_ne_peut_pas_annuler_la_reservation_d_un_autre() {
        Utilisateur autre = new Utilisateur();
        autre.setId(99L);
        Reservation reservation = new Reservation();
        reservation.setId(21L);
        reservation.setParticipant(participant);
        reservation.setEvenement(evenement);
        reservation.setNombrePlaces(1);
        lenient().when(reservations.findById(21L)).thenReturn(Optional.of(reservation));

        assertThrows(ApiException.class, () -> service.annuler(21L, autre));
    }

    @Test
    void un_billet_deja_utilise_empeche_l_annulation() {
        Reservation reservation = new Reservation();
        reservation.setId(22L);
        reservation.setParticipant(participant);
        reservation.setEvenement(evenement);
        reservation.setNombrePlaces(1);
        Billet utilise = new Billet();
        utilise.setStatut(StatutBillet.UTILISE);
        lenient().when(reservations.findById(22L)).thenReturn(Optional.of(reservation));
        lenient().when(billets.findByReservation(reservation)).thenReturn(List.of(utilise));

        assertThrows(ApiException.class, () -> service.annuler(22L, participant));
    }

    @Test
    void une_deuxieme_reservation_confirmee_pour_le_meme_evenement_est_refusee() {
        lenient().when(reservations.existsByParticipantAndEvenementAndStatut(
                participant, evenement, StatutReservation.CONFIRMEE)).thenReturn(true);

        ApiException e = assertThrows(ApiException.class, () -> service.reserver(1L, 1, participant));
        assertTrue(e.getMessage().toLowerCase().contains("deja"));
        assertEquals(10, evenement.getPlacesDisponibles());
        verify(billets, never()).save(any(Billet.class));
    }

    @Test
    void une_nouvelle_reservation_est_autorisee_si_la_precedente_a_ete_annulee() {
        lenient().when(reservations.existsByParticipantAndEvenementAndStatut(
                participant, evenement, StatutReservation.CONFIRMEE)).thenReturn(false);

        Reservation r = service.reserver(1L, 2, participant);

        assertEquals(StatutReservation.CONFIRMEE, r.getStatut());
        assertEquals(8, evenement.getPlacesDisponibles());
    }

    @Test
    void le_verrou_pessimiste_precede_la_verification_anti_doublon_contre_la_concurrence() {
        service.reserver(1L, 1, participant);

        InOrder ordre = Mockito.inOrder(evenements, reservations, billets);
        ordre.verify(evenements).findByIdForUpdate(1L);
        ordre.verify(reservations).existsByParticipantAndEvenementAndStatut(
                participant, evenement, StatutReservation.CONFIRMEE);
        ordre.verify(evenements).save(evenement);
        ordre.verify(billets).save(any(Billet.class));
    }
}
