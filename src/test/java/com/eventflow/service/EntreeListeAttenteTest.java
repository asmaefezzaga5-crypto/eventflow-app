package com.eventflow.domain;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.Test;

class EntreeListeAttenteTest {

    @Test
    void une_nouvelle_demande_est_en_attente_sans_echeance_ni_reservation() {
        EntreeListeAttente entree = new EntreeListeAttente();

        assertEquals(StatutAttente.EN_ATTENTE, entree.getStatut());
        assertNull(entree.getDateProposition());
        assertNull(entree.getDateLimiteConfirmation());
        assertNull(entree.getDateCloture());
        assertNull(entree.getReservation());
    }

    @Test
    void seules_les_demandes_en_attente_ou_proposees_sont_ouvertes() {
        assertTrue(StatutAttente.EN_ATTENTE.estActive());
        assertTrue(StatutAttente.PROPOSEE.estActive());
        assertFalse(StatutAttente.CONFIRMEE.estActive());
        assertFalse(StatutAttente.EXPIREE.estActive());
        assertFalse(StatutAttente.ANNULEE.estActive());
    }
}
