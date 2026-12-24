package com.eventflow.domain;

/** Issue d'un scan de billet par l'organisateur. */
public enum ResultatScan {
    /** Billet authentique et valide : acces autorise, le billet passe a UTILISE. */
    VALIDE,
    /** Billet deja scanne auparavant. */
    DEJA_UTILISE,
    /** QR Code falsifie, illisible, inconnu ou appartenant a un autre evenement. */
    INVALIDE,
    /** Billet annule (reservation annulee) ou evenement annule. */
    ANNULE,
    /** Evenement termine : le billet n'ouvre plus l'acces. */
    EVENEMENT_TERMINE,
    /** L'evenement choisi n'appartient pas a l'organisateur connecte. */
    EVENEMENT_NON_AUTORISE
}
