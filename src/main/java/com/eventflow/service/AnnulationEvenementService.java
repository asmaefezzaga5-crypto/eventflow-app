package com.eventflow.service;

import com.eventflow.domain.Billet;
import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutAttente;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.TypeNotification;
import com.eventflow.event.EvenementAnnuleEvent;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EntreeListeAttenteRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/** Quand un evenement est annule : reservations et billets annules, demandes d'attente annulees (historique conserve), participants prevenus. */
@Service
public class AnnulationEvenementService {

    private final EvenementRepository evenements;
    private final ReservationRepository reservations;
    private final BilletRepository billets;
    private final EntreeListeAttenteRepository attente;
    private final NotificationService notifications;

    public AnnulationEvenementService(EvenementRepository evenements, ReservationRepository reservations,
                                      BilletRepository billets, EntreeListeAttenteRepository attente,
                                      NotificationService notifications) {
        this.evenements = evenements;
        this.reservations = reservations;
        this.billets = billets;
        this.attente = attente;
        this.notifications = notifications;
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void surEvenementAnnule(EvenementAnnuleEvent evenement) {
        traiter(evenement.evenementId());
    }

    @Transactional
    public void traiter(Long evenementId) {
        Optional<Evenement> trouve = evenements.findById(evenementId);
        if (trouve.isEmpty()) {
            return;
        }
        Evenement evenement = trouve.get();
        String message = "L'evenement « " + evenement.getTitre() + " » a ete annule par l'organisateur.";

        for (Reservation reservation : reservations
                .findByEvenementAndStatutOrderByDateReservationAsc(evenement, StatutReservation.CONFIRMEE)) {
            List<Billet> billetsReservation = billets.findByReservation(reservation);
            for (Billet billet : billetsReservation) {
                if (billet.getStatut() == StatutBillet.VALIDE) {
                    billet.setStatut(StatutBillet.ANNULE);
                }
            }
            billets.saveAll(billetsReservation);
            reservation.setStatut(StatutReservation.ANNULEE);
            reservations.save(reservation);
            notifications.notifier(reservation.getParticipant(), TypeNotification.EVENEMENT_ANNULE,
                    "Evenement annule", message);
        }

        // Les demandes ouvertes sont annulees (jamais supprimees) : l'historique de la liste d'attente est conserve.
        LocalDateTime maintenant = LocalDateTime.now();
        List<EntreeListeAttente> ouvertes = attente.findByEvenementOrderByIdAsc(evenement).stream()
                .filter(entree -> entree.getStatut().estActive())
                .toList();
        for (EntreeListeAttente entree : ouvertes) {
            notifications.notifier(entree.getParticipant(), TypeNotification.EVENEMENT_ANNULE,
                    "Evenement annule", message);
            entree.setStatut(StatutAttente.ANNULEE);
            entree.setDateCloture(maintenant);
        }
        attente.saveAll(ouvertes);
    }
}
