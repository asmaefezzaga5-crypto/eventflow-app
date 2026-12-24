package com.eventflow.dto;

import java.time.LocalDateTime;

/** Une entree validee a l'evenement. */
public record HistoriqueValidation(Long billetId, String participantNom, LocalDateTime dateValidation,
                                   String siege) {
}
