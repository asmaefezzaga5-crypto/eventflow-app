package com.eventflow.dto;

import com.eventflow.domain.StatutBillet;
import java.time.LocalDateTime;

/** Vue d'un billet pour l'organisateur : jamais le code QR ni sa signature. */
public record BilletResume(Long id, StatutBillet statut, LocalDateTime dateValidation, String siege) {
}
