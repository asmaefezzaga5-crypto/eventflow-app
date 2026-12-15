package com.eventflow.dto;

import com.eventflow.domain.Utilisateur;
import java.time.LocalDateTime;

public record ParticipantEvenement(Long reservationId, Utilisateur participant, int nombrePlaces,
                                   int nbPresents, LocalDateTime dateReservation) {
}
