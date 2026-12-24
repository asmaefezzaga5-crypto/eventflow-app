package com.eventflow.service;

import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class ExpirationListeAttenteTaskTest {

    @Mock
    private ListeAttenteService listeAttente;

    @Test
    void chaque_evenement_ayant_des_propositions_echues_est_traite() {
        when(listeAttente.evenementsAvecPropositionsExpirees()).thenReturn(List.of(1L, 2L));
        when(listeAttente.expirerPourEvenement(1L)).thenReturn(2);
        when(listeAttente.expirerPourEvenement(2L)).thenReturn(1);

        new ExpirationListeAttenteTask(listeAttente).expirer();

        verify(listeAttente).expirerPourEvenement(1L);
        verify(listeAttente).expirerPourEvenement(2L);
    }

    @Test
    void l_echec_sur_un_evenement_n_empeche_pas_le_traitement_des_autres() {
        when(listeAttente.evenementsAvecPropositionsExpirees()).thenReturn(List.of(1L, 2L));
        doThrow(new IllegalStateException("boum")).when(listeAttente).expirerPourEvenement(1L);
        when(listeAttente.expirerPourEvenement(2L)).thenReturn(1);

        new ExpirationListeAttenteTask(listeAttente).expirer();

        verify(listeAttente).expirerPourEvenement(2L);
    }
}
