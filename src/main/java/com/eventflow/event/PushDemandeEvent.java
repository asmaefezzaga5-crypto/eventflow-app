package com.eventflow.event;

/** Demande d'envoi d'une notification push, traitee apres la validation de la transaction. */
public record PushDemandeEvent(String jeton, String titre, String contenu) {
}
