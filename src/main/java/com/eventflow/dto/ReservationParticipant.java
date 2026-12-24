package com.eventflow.dto;

import com.eventflow.domain.StatutReservation;
import java.time.LocalDateTime;
import java.util.List;

/** Reservation d'un participant vue par l'organisateur : nom seulement (minimisation des donnees). */
public record ReservationParticipant(Long reservationId, String participantNom, int nombrePlaces,
                                     StatutReservation statut, LocalDateTime dateReservation,
                                     List<BilletResume> billets) {
}
