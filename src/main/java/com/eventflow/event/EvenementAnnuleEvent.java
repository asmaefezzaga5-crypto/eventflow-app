package com.eventflow.event;

/** Un evenement vient d'etre annule par son organisateur. */
public record EvenementAnnuleEvent(Long evenementId) {
}
