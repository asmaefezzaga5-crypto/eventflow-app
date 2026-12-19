package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.eventflow.domain.Avis;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.AvisRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class AvisServiceTest {

    @Mock
    private AvisRepository avis;

    @Mock
    private EvenementRepository evenements;

    @Mock
    private ReservationRepository reservations;

    private AvisService service;
    private Utilisateur utilisateur;

    @BeforeEach
    void preparer() {
        service = new AvisService(avis, evenements, reservations, true);
        utilisateur = new Utilisateur();
        utilisateur.setId(1L);
    }

    private Evenement evenement(long id, LocalDateTime dateFin) {
        Evenement e = new Evenement();
        e.setId(id);
        e.setStatut(StatutEvenement.APPROUVE);
        e.setDateFin(dateFin);
        return e;
    }

    private Reservation reservation(Evenement e, StatutReservation statut) {
        Reservation r = new Reservation();
        r.setParticipant(utilisateur);
        r.setEvenement(e);
        r.setStatut(statut);
        return r;
    }

    @Test
    void refuse_une_note_hors_limites() {
        assertThrows(ApiException.class, () -> service.laisser(utilisateur, 5L, 0, "x"));
        assertThrows(ApiException.class, () -> service.laisser(utilisateur, 5L, 6, "x"));
        verify(avis, never()).save(any(Avis.class));
    }

    @Test
    void refuse_un_commentaire_trop_long() {
        String long1001 = "a".repeat(AvisService.COMMENTAIRE_MAX + 1);
        assertThrows(ApiException.class, () -> service.laisser(utilisateur, 5L, 4, long1001));
    }

    @Test
    void refuse_si_l_evenement_n_est_pas_termine() {
        Evenement e = evenement(5L, LocalDateTime.now().plusDays(2));
        when(evenements.findById(5L)).thenReturn(Optional.of(e));

        assertThrows(ApiException.class, () -> service.laisser(utilisateur, 5L, 4, "Super"));
        verify(avis, never()).save(any(Avis.class));
    }

    @Test
    void refuse_si_pas_de_reservation_confirmee() {
        Evenement e = evenement(5L, LocalDateTime.now().minusDays(1));
        when(evenements.findById(5L)).thenReturn(Optional.of(e));
        when(reservations.findByParticipantOrderByDateReservationDesc(utilisateur))
                .thenReturn(List.of(reservation(e, StatutReservation.ANNULEE)));

        assertThrows(ApiException.class, () -> service.laisser(utilisateur, 5L, 4, "Super"));
        verify(avis, never()).save(any(Avis.class));
    }

    @Test
    void enregistre_un_avis_de_participant() {
        Evenement e = evenement(5L, LocalDateTime.now().minusDays(1));
        when(evenements.findById(5L)).thenReturn(Optional.of(e));
        when(reservations.findByParticipantOrderByDateReservationDesc(utilisateur))
                .thenReturn(List.of(reservation(e, StatutReservation.CONFIRMEE)));
        when(avis.findByUtilisateurAndEvenementId(utilisateur, 5L)).thenReturn(Optional.empty());
        when(avis.save(any(Avis.class))).thenAnswer(inv -> inv.getArgument(0));

        Avis resultat = service.laisser(utilisateur, 5L, 4, "  Tres bien  ");

        assertEquals(4, resultat.getNote());
        assertEquals("Tres bien", resultat.getCommentaire());
        assertEquals(e, resultat.getEvenement());
    }

    @Test
    void un_commentaire_vide_devient_null() {
        Evenement e = evenement(5L, LocalDateTime.now().minusDays(1));
        when(evenements.findById(5L)).thenReturn(Optional.of(e));
        when(reservations.findByParticipantOrderByDateReservationDesc(utilisateur))
                .thenReturn(List.of(reservation(e, StatutReservation.CONFIRMEE)));
        when(avis.findByUtilisateurAndEvenementId(utilisateur, 5L)).thenReturn(Optional.empty());
        when(avis.save(any(Avis.class))).thenAnswer(inv -> inv.getArgument(0));

        assertNull(service.laisser(utilisateur, 5L, 5, "   ").getCommentaire());
    }

    @Test
    void un_deuxieme_avis_remplace_le_premier() {
        Evenement e = evenement(5L, LocalDateTime.now().minusDays(1));
        Avis existant = new Avis();
        existant.setNote(2);
        when(evenements.findById(5L)).thenReturn(Optional.of(e));
        when(reservations.findByParticipantOrderByDateReservationDesc(utilisateur))
                .thenReturn(List.of(reservation(e, StatutReservation.CONFIRMEE)));
        when(avis.findByUtilisateurAndEvenementId(utilisateur, 5L)).thenReturn(Optional.of(existant));
        when(avis.save(any(Avis.class))).thenAnswer(inv -> inv.getArgument(0));

        Avis resultat = service.laisser(utilisateur, 5L, 5, "Finalement top");

        assertTrue(resultat == existant);
        assertEquals(5, existant.getNote());
    }

    @Test
    void le_controle_de_fin_peut_etre_desactive() {
        service = new AvisService(avis, evenements, reservations, false);
        Evenement e = evenement(5L, LocalDateTime.now().plusDays(3));
        when(evenements.findById(5L)).thenReturn(Optional.of(e));
        when(reservations.findByParticipantOrderByDateReservationDesc(utilisateur))
                .thenReturn(List.of(reservation(e, StatutReservation.CONFIRMEE)));
        when(avis.findByUtilisateurAndEvenementId(utilisateur, 5L)).thenReturn(Optional.empty());
        when(avis.save(any(Avis.class))).thenAnswer(inv -> inv.getArgument(0));

        assertEquals(3, service.laisser(utilisateur, 5L, 3, null).getNote());
    }

    @Test
    void moyenne_arrondie_a_une_decimale() {
        when(avis.moyenne(5L)).thenReturn(4.3333);
        assertEquals(4.3, service.moyenne(5L));
    }

    @Test
    void moyenne_nulle_sans_avis() {
        when(avis.moyenne(5L)).thenReturn(null);
        assertNull(service.moyenne(5L));
    }

    @Test
    void supprimer_est_idempotent() {
        when(avis.findByUtilisateurAndEvenementId(utilisateur, 5L)).thenReturn(Optional.empty());
        assertTrue(service.supprimer(utilisateur, 5L));
        verify(avis, never()).delete(any(Avis.class));
    }
}
