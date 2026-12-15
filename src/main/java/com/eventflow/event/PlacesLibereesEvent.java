package com.eventflow.event;

/** Des places se sont liberees sur un evenement (annulation, capacite augmentee) : la liste d'attente peut avancer. */
public record PlacesLibereesEvent(Long evenementId) {
}
