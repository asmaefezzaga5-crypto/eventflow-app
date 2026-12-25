package com.eventflow.service;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.Siege;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.event.PlacesLibereesEvent;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Objects;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Reservation de places (BF-11), mise a jour des places (BF-12) et generation des billets (BF-14). */
@Service
public class ReservationService {

    public static final int PLACES_MAX_PAR_RESERVATION = 10;

    private final EvenementRepository evenements;
    private final ReservationRepository reservations;
    private final BilletRepository billets;
    private final QrCodeService qrCodes;
    private final NotificationService notifications;
    private final ApplicationEventPublisher publisher;
    private final PlanSalleService planSalles;

    public ReservationService(EvenementRepository evenements, ReservationRepository reservations,
                              BilletRepository billets, QrCodeService qrCodes,
                              NotificationService notifications, ApplicationEventPublisher publisher,
                              PlanSalleService planSalles) {
        this.evenements = evenements;
        this.reservations = reservations;
        this.billets = billets;
        this.qrCodes = qrCodes;
        this.notifications = notifications;
        this.publisher = publisher;
        this.planSalles = planSalles;
    }

    /** Reservation sans choix de sieges (evenement libre, ou attribution automatique si les places sont numerotees). */
    @Transactional
    public Reservation reserver(Long evenementId, int nombrePlaces, Utilisateur participant) {
        return reserver(evenementId, nombrePlaces, null, participant);
    }

    /** Regles d'ouverture, de doublon et de capacite. */
    private void verifierReservable(Evenement evenement, int nombrePlaces, Utilisateur participant) {
        if (evenement.getStatut() != StatutEvenement.APPROUVE) {
            throw ApiException.demandeInvalide("Cet evenement n'est pas ouvert aux reservations");
        }
        if (!evenement.getDateDebut().isAfter(LocalDateTime.now())) {
            throw ApiException.demandeInvalide("Les reservations sont closes : l'evenement a deja commence");
        }
        if (reservations.existsByParticipantAndEvenementAndStatut(
                participant, evenement, StatutReservation.CONFIRMEE)) {
            throw ApiException.demandeInvalide("Vous avez deja une reservation confirmee pour cet evenement");
        }
        int restantes = evenement.getPlacesDisponibles();
        if (restantes < nombrePlaces) {
            throw ApiException.demandeInvalide(restantes == 0
                    ? "Evenement complet"
                    : "Places insuffisantes : il reste " + restantes + " place(s)");
        }
    }

    /** Sieges demandes, ou null si le participant n'en choisit pas. */
    private List<Siege> choisirSieges(Evenement evenement, List<Long> siegeIds, int nombrePlaces) {
        if (siegeIds == null || siegeIds.isEmpty()) {
            return null;
        }
        if (!evenement.isPlacesNumerotees()) {
            throw ApiException.demandeInvalide("Cet evenement n'a pas de places numerotees");
        }
        return planSalles.verifierChoix(evenement, siegeIds, nombrePlaces);
    }

    @Transactional
    public Reservation reserver(Long evenementId, int nombrePlaces, List<Long> siegeIds, Utilisateur participant) {
        if (nombrePlaces < 1 || nombrePlaces > PLACES_MAX_PAR_RESERVATION) {
            throw ApiException.demandeInvalide(
                    "Le nombre de places doit etre compris entre 1 et " + PLACES_MAX_PAR_RESERVATION);
        }
        // Verrou en ecriture : la verification de capacite et la decrementation sont atomiques (BNF-10)
        Evenement evenement = evenements.findByIdForUpdate(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        verifierReservable(evenement, nombrePlaces, participant);
        List<Siege> choisis = choisirSieges(evenement, siegeIds, nombrePlaces);

        Reservation reservation = creerReservationConfirmee(evenement, nombrePlaces, participant, choisis);
        notifications.notifier(participant, TypeNotification.CONFIRMATION, "Reservation confirmee",
                "Votre reservation de " + nombrePlaces + " place(s) pour « " + evenement.getTitre()
                        + " » est confirmee.");
        return reservation;
    }

    /**
     * Cree une reservation confirmee et ses billets. L'evenement doit deja etre verrouille par l'appelant
     * et sa capacite verifiee (reservation directe ou promotion depuis la liste d'attente).
     */
    @Transactional
    public Reservation creerReservationConfirmee(Evenement evenement, int nombrePlaces, Utilisateur participant) {
        return creerReservationConfirmee(evenement, nombrePlaces, participant, null);
    }

    /** Variante avec sieges deja choisis ; pour un evenement numerote sans choix, les premiers sieges libres sont attribues. */
    @Transactional
    public Reservation creerReservationConfirmee(Evenement evenement, int nombrePlaces, Utilisateur participant,
                                                 List<Siege> sieges) {
        List<Siege> attribues = null;
        if (evenement.isPlacesNumerotees()) {
            attribues = sieges != null ? sieges : planSalles.premiersLibres(evenement, nombrePlaces);
            planSalles.occuper(attribues);
        }
        evenement.setPlacesDisponibles(evenement.getPlacesDisponibles() - nombrePlaces);
        evenements.save(evenement);

        Reservation reservation = new Reservation();
        reservation.setParticipant(participant);
        reservation.setEvenement(evenement);
        reservation.setNombrePlaces(nombrePlaces);
        reservation.setStatut(StatutReservation.CONFIRMEE);
        reservation = reservations.save(reservation);

        for (int i = 0; i < nombrePlaces; i++) {
            Billet billet = new Billet();
            billet.setReservation(reservation);
            billet.setCodeQR(qrCodes.generer());
            if (attribues != null) {
                billet.setSiege(attribues.get(i));
            }
            billets.save(billet);
        }
        return reservation;
    }

    @Transactional
    public Reservation annuler(Long reservationId, Utilisateur participant) {
        Reservation reservation = reservations.findById(reservationId)
                .orElseThrow(() -> ApiException.introuvable("Reservation introuvable"));
        if (!reservation.getParticipant().getId().equals(participant.getId())) {
            throw ApiException.interdit("Cette reservation ne vous appartient pas");
        }
        if (reservation.getStatut() == StatutReservation.ANNULEE) {
            throw ApiException.demandeInvalide("Cette reservation est deja annulee");
        }

        Evenement evenement = evenements.findByIdForUpdate(reservation.getEvenement().getId())
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        if (!LocalDateTime.now().isBefore(evenement.getDateDebut())) {
            throw ApiException.demandeInvalide("Annulation impossible : l'evenement a deja commence");
        }
        List<Billet> billetsReservation = billets.findByReservation(reservation);
        boolean dejaUtilise = billetsReservation.stream().anyMatch(b -> b.getStatut() == StatutBillet.UTILISE);
        if (dejaUtilise) {
            throw ApiException.demandeInvalide("Annulation impossible : un billet a deja ete utilise");
        }

        billetsReservation.forEach(b -> b.setStatut(StatutBillet.ANNULE));
        billets.saveAll(billetsReservation);
        List<Siege> aLiberer = billetsReservation.stream().map(Billet::getSiege).filter(Objects::nonNull).toList();
        if (!aLiberer.isEmpty()) {
            planSalles.liberer(aLiberer);
        }

        int places = evenement.getPlacesDisponibles() + reservation.getNombrePlaces();
        evenement.setPlacesDisponibles(Math.min(places, evenement.getCapacite()));
        evenements.save(evenement);

        reservation.setStatut(StatutReservation.ANNULEE);
        Reservation annulee = reservations.save(reservation);
        // La liste d'attente avance apres la validation de cette transaction
        publisher.publishEvent(new PlacesLibereesEvent(evenement.getId()));
        return annulee;
    }

    @Transactional(readOnly = true)
    public List<Reservation> mesReservations(Utilisateur participant) {
        return reservations.findByParticipantOrderByDateReservationDesc(participant);
    }

    @Transactional(readOnly = true)
    public List<Billet> mesBillets(Utilisateur participant) {
        return billets.findDuParticipant(participant);
    }

    @Transactional(readOnly = true)
    public List<Billet> billetsDe(Reservation reservation) {
        return billets.findByReservation(reservation);
    }
}
