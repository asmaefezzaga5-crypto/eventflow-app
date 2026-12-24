package com.eventflow.dto;

import com.eventflow.domain.StatutAttente;
import java.time.LocalDateTime;

/** Demande vue par l'organisateur : nom seulement (pas d'e-mail), rang 0 hors de la file d'attente. */
public record DemandeAttente(Long id, String participantNom, int nombrePlaces, int rang, StatutAttente statut,
                             LocalDateTime dateInscription, LocalDateTime dateProposition,
                             LocalDateTime dateLimiteConfirmation, LocalDateTime dateCloture) {
}
