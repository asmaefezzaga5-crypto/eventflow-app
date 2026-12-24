package com.eventflow.service;

import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class GenerationCertificatsTaskTest {

    @Mock
    private CertificatService certificats;

    @Test
    void chaque_evenement_termine_a_traiter_est_genere() {
        when(certificats.evenementsAGenerer(30)).thenReturn(List.of(1L, 2L));
        when(certificats.genererAutomatiquement(1L)).thenReturn(3);
        when(certificats.genererAutomatiquement(2L)).thenReturn(0);

        new GenerationCertificatsTask(certificats, true, 30).generer();

        verify(certificats).genererAutomatiquement(1L);
        verify(certificats).genererAutomatiquement(2L);
    }

    @Test
    void l_echec_sur_un_evenement_n_empeche_pas_les_autres() {
        when(certificats.evenementsAGenerer(30)).thenReturn(List.of(1L, 2L));
        doThrow(new IllegalStateException("boum")).when(certificats).genererAutomatiquement(1L);
        when(certificats.genererAutomatiquement(2L)).thenReturn(1);

        new GenerationCertificatsTask(certificats, true, 30).generer();

        verify(certificats).genererAutomatiquement(2L);
    }

    @Test
    void la_tache_est_inerte_quand_la_generation_automatique_est_desactivee() {
        new GenerationCertificatsTask(certificats, false, 30).generer();

        verify(certificats, never()).evenementsAGenerer(30);
        verify(certificats, never()).genererAutomatiquement(1L);
    }
}
