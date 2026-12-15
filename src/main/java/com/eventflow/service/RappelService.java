package com.eventflow.service;

import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.TypeNotification;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Rappel envoye aux participants 24 h avant le debut de l'evenement (BF-23). */
@Service
public class RappelService {

    private static final DateTimeFormatter FORMAT = DateTimeFormatter.ofPattern("dd/MM/yyyy 'a' HH:mm");

    private final ReservationRepository reservations;
    private final NotificationService notifications;

    public RappelService(ReservationRepository reservations, NotificationService notifications) {
        this.reservations = reservations;
        this.notifications = notifications;
    }

    @Scheduled(cron = "${eventflow.rappels.cron}")
    @Transactional
    public int envoyerRappels() {
        LocalDateTime maintenant = LocalDateTime.now();
        List<Reservation> aRappeler = reservations.aRappeler(
                StatutReservation.CONFIRMEE, maintenant, maintenant.plusHours(24));
        for (Reservation r : aRappeler) {
            notifications.notifier(r.getParticipant(), TypeNotification.RAPPEL,
                    "Rappel : " + r.getEvenement().getTitre(),
                    "L'evenement « " + r.getEvenement().getTitre() + " » commence le "
                            + FORMAT.format(r.getEvenement().getDateDebut()) + ". N'oubliez pas votre billet !");
            r.setRappelEnvoye(true);
        }
        reservations.saveAll(aRappeler);
        return aRappeler.size();
    }
}
