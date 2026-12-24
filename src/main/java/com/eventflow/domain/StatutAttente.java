package com.eventflow.domain;

/** Etat d'une demande sur la liste d'attente d'un evenement. Les demandes ne sont jamais supprimees (historique). */
public enum StatutAttente {
    /** Dans la file : rang calcule d'apres l'ordre d'inscription. */
    EN_ATTENTE,
    /** Une place est proposee et retenue ; elle doit etre confirmee avant l'echeance. */
    PROPOSEE,
    /** Proposition confirmee : la reservation et les billets ont ete crees. */
    CONFIRMEE,
    /** Proposition non confirmee avant l'echeance : les places ont ete rendues. */
    EXPIREE,
    /** Demande retiree par le participant, refusee, ou evenement annule. */
    ANNULEE;

    /** Demandes encore ouvertes : au plus une par participant et par evenement. */
    public boolean estActive() {
        return this == EN_ATTENTE || this == PROPOSEE;
    }
}
