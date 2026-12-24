package com.eventflow.dto;

/** Participant present a l'evenement (billet utilise, reservation confirmee) et etat de son certificat. */
public record ParticipantEligible(String participantNom, boolean certificatDelivre, String numero) {
}
