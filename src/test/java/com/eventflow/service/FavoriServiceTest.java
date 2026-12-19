package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.Favori;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.FavoriRepository;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class FavoriServiceTest {

    @Mock
    private FavoriRepository favoris;

    @Mock
    private EvenementRepository evenements;

    private FavoriService service;
    private Utilisateur utilisateur;

    @BeforeEach
    void preparer() {
        service = new FavoriService(favoris, evenements);
        utilisateur = new Utilisateur();
        utilisateur.setId(1L);
    }

    private Evenement evenement(long id, StatutEvenement statut) {
        Evenement e = new Evenement();
        e.setId(id);
        e.setStatut(statut);
        return e;
    }

    @Test
    void ajouter_enregistre_un_favori() {
        when(evenements.findById(5L)).thenReturn(Optional.of(evenement(5L, StatutEvenement.APPROUVE)));
        when(favoris.existsByUtilisateurAndEvenementId(utilisateur, 5L)).thenReturn(false);

        assertTrue(service.ajouter(utilisateur, 5L));

        verify(favoris).save(any(Favori.class));
    }

    @Test
    void ajouter_deux_fois_ne_cree_pas_de_doublon() {
        when(evenements.findById(5L)).thenReturn(Optional.of(evenement(5L, StatutEvenement.APPROUVE)));
        when(favoris.existsByUtilisateurAndEvenementId(utilisateur, 5L)).thenReturn(true);

        assertTrue(service.ajouter(utilisateur, 5L));

        verify(favoris, never()).save(any(Favori.class));
    }

    @Test
    void un_evenement_non_approuve_ne_peut_pas_etre_mis_en_favori() {
        when(evenements.findById(5L)).thenReturn(Optional.of(evenement(5L, StatutEvenement.MASQUE)));

        assertThrows(ApiException.class, () -> service.ajouter(utilisateur, 5L));
    }

    @Test
    void un_evenement_inconnu_est_refuse() {
        when(evenements.findById(9L)).thenReturn(Optional.empty());

        assertThrows(ApiException.class, () -> service.ajouter(utilisateur, 9L));
    }

    @Test
    void retirer_supprime_le_favori_existant() {
        Favori f = new Favori();
        when(favoris.findByUtilisateurAndEvenementId(utilisateur, 5L)).thenReturn(Optional.of(f));

        assertTrue(service.retirer(utilisateur, 5L));

        verify(favoris).delete(f);
    }

    @Test
    void retirer_un_favori_absent_est_sans_effet() {
        when(favoris.findByUtilisateurAndEvenementId(utilisateur, 5L)).thenReturn(Optional.empty());

        assertTrue(service.retirer(utilisateur, 5L));

        verify(favoris, never()).delete(any(Favori.class));
    }

    @Test
    void lister_ne_renvoie_que_les_evenements_approuves() {
        Favori visible = new Favori();
        visible.setEvenement(evenement(1L, StatutEvenement.APPROUVE));
        Favori masque = new Favori();
        masque.setEvenement(evenement(2L, StatutEvenement.MASQUE));
        when(favoris.findByUtilisateurOrderByDateAjoutDesc(utilisateur)).thenReturn(List.of(visible, masque));

        List<Evenement> resultat = service.lister(utilisateur);

        assertEquals(1, resultat.size());
        assertEquals(1L, resultat.get(0).getId());
    }
}
