package com.eventflow.service;

import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.event.PlacesLibereesEvent;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.EntreeListeAttenteRepository;
import com.eventflow.repository.EvenementRepository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/** Liste d'attente d'un evenement complet et promotion automatique du premier inscrit (BF-16). */
@Service
public class ListeAttenteService {

    private static final int PROMOTIONS_MAX_PAR_PASSAGE = 100;

    private final EntreeListeAttenteRepository attente;
    private final EvenementRepository evenements;
    private final ReservationService reservationService;
    private final NotificationService notifications;

    public ListeAttenteService(EntreeListeAttenteRepository attente, EvenementRepository evenements,
                               ReservationService reservationService, NotificationService notifications) {
        this.attente = attente;
        this.evenements = evenements;
        this.reservationService = reservationService;
        this.notifications = notifications;
    }

    @Transactional
    public EntreeListeAttente rejoindre(Long evenementId, int nombrePlaces, Utilisateur participant) {
        if (nombrePlaces < 1 || nombrePlaces > ReservationService.PLACES_MAX_PAR_RESERVATION) {
            throw ApiException.demandeInvalide("Le nombre de places doit etre compris entre 1 et "
                    + ReservationService.PLACES_MAX_PAR_RESERVATION);
        }
        Evenement evenement = evenements.findByIdForUpdate(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        if (evenement.getStatut() != StatutEvenement.APPROUVE
                || !evenement.getDateDebut().isAfter(LocalDateTime.now())) {
            throw ApiException.demandeInvalide("Cet evenement n'accepte plus d'inscriptions");
        }
        if (evenement.getPlacesDisponibles() >= nombrePlaces) {
            throw ApiException.demandeInvalide("Des places sont disponibles : reservez directement");
        }
        if (attente.existsByParticipantAndEvenement(participant, evenement)) {
            throw ApiException.demandeInvalide("Vous etes deja sur la liste d'attente de cet evenement");
        }

        EntreeListeAttente entree = new EntreeListeAttente();
        entree.setParticipant(participant);
        entree.setEvenement(evenement);
        entree.setNombrePlaces(nombrePlaces);
        entree = attente.save(entree);

        notifications.notifier(participant, TypeNotification.CONFIRMATION, "Liste d'attente",
                "Vous etes en position " + rang(entree) + " sur la liste d'attente de « "
                        + evenement.getTitre() + " ».");
        return entree;
    }

    @Transactional
    public boolean quitter(Long evenementId, Utilisateur participant) {
        Evenement evenement = evenements.findById(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        EntreeListeAttente entree = attente.findByParticipantAndEvenement(participant, evenement)
                .orElseThrow(() -> ApiException.introuvable("Vous n'etes pas sur la liste d'attente"));
        attente.delete(entree);
        return true;
    }

    @Transactional(readOnly = true)
    public List<EntreeListeAttente> mesAttentes(Utilisateur participant) {
        return attente.findByParticipantOrderByDateInscriptionDesc(participant);
    }

    /** Rang dans la file : 1 pour le premier inscrit. */
    @Transactional(readOnly = true)
    public int rang(EntreeListeAttente entree) {
        return (int) attente.countByEvenementAndIdLessThan(entree.getEvenement(), entree.getId()) + 1;
    }

    /** Appelee apres chaque liberation de places, dans une nouvelle transaction. */
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void surPlacesLiberees(PlacesLibereesEvent evenement) {
        promouvoir(evenement.evenementId());
    }

    /**
     * Promeut les premiers inscrits tant que leur demande tient dans les places disponibles.
     * L'ordre d'arrivee est strict : si le premier demande plus de places qu'il n'y en a, la file attend.
     */
    @Transactional
    public int promouvoir(Long evenementId) {
        Optional<Evenement> trouve = evenements.findByIdForUpdate(evenementId);
        if (trouve.isEmpty()) {
            return 0;
        }
        Evenement evenement = trouve.get();
        if (evenement.getStatut() != StatutEvenement.APPROUVE
                || !evenement.getDateDebut().isAfter(LocalDateTime.now())) {
            return 0;
        }
        int promus = 0;
        while (promus < PROMOTIONS_MAX_PAR_PASSAGE) {
            Optional<EntreeListeAttente> tete = attente.findFirstByEvenementOrderByIdAsc(evenement);
            if (tete.isEmpty() || tete.get().getNombrePlaces() > evenement.getPlacesDisponibles()) {
                break;
            }
            EntreeListeAttente entree = tete.get();
            reservationService.creerReservationConfirmee(evenement, entree.getNombrePlaces(), entree.getParticipant());
            attente.delete(entree);
            notifications.notifier(entree.getParticipant(), TypeNotification.PLACE_LIBEREE,
                    "Une place s'est liberee",
                    "Votre reservation de " + entree.getNombrePlaces() + " place(s) pour « "
                            + evenement.getTitre() + " » est confirmee, vos billets sont disponibles.");
            promus++;
        }
        return promus;
    }
}
