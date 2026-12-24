package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.StatutAttente;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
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
class AnnulationEvenementServiceTest {

    @Mock private EvenementRepository evenements;
    @Mock private ReservationRepository reservations;
    @Mock private BilletRepository billets;
    @Mock private EntreeListeAttenteRepository attente;
    @Mock private NotificationService notifications;

    private AnnulationEvenementService service;
    private Evenement evenement;

    @BeforeEach
    void preparer() {
        service = new AnnulationEvenementService(evenements, reservations, billets, attente, notifications);
        evenement = new Evenement();
        evenement.setId(1L);
        evenement.setTitre("Conference IA");
        lenient().when(evenements.findById(1L)).thenReturn(Optional.of(evenement));
    }

    private EntreeListeAttente entree(long id, StatutAttente statut) {
        Utilisateur p = new Utilisateur();
        p.setId(id);
        EntreeListeAttente e = new EntreeListeAttente();
        e.setId(id);
        e.setParticipant(p);
        e.setEvenement(evenement);
        e.setNombrePlaces(1);
        e.setStatut(statut);
        return e;
    }

    @Test
    void l_annulation_d_un_evenement_annule_les_demandes_ouvertes_sans_les_supprimer() {
        EntreeListeAttente enAttente = entree(1, StatutAttente.EN_ATTENTE);
        EntreeListeAttente proposee = entree(2, StatutAttente.PROPOSEE);
        EntreeListeAttente confirmee = entree(3, StatutAttente.CONFIRMEE);
        EntreeListeAttente expiree = entree(4, StatutAttente.EXPIREE);
        EntreeListeAttente annulee = entree(5, StatutAttente.ANNULEE);
        org.mockito.Mockito.when(attente.findByEvenementOrderByIdAsc(evenement))
                .thenReturn(List.of(enAttente, proposee, confirmee, expiree, annulee));

        service.traiter(1L);

        assertEquals(StatutAttente.ANNULEE, enAttente.getStatut());
        assertEquals(StatutAttente.ANNULEE, proposee.getStatut());
        assertNotNull(enAttente.getDateCloture());
        // l'historique deja clos n'est pas touche
        assertEquals(StatutAttente.CONFIRMEE, confirmee.getStatut());
        assertEquals(StatutAttente.EXPIREE, expiree.getStatut());
        assertNull(confirmee.getDateCloture());
        verify(notifications).notifier(eq(enAttente.getParticipant()), eq(TypeNotification.EVENEMENT_ANNULE),
                anyString(), anyString());
        verify(notifications).notifier(eq(proposee.getParticipant()), eq(TypeNotification.EVENEMENT_ANNULE),
                anyString(), anyString());
        verify(notifications, never()).notifier(eq(confirmee.getParticipant()), eq(TypeNotification.EVENEMENT_ANNULE),
                anyString(), anyString());
        verify(attente, never()).deleteAll(any());
        verify(attente, never()).delete(any(EntreeListeAttente.class));
    }
}
