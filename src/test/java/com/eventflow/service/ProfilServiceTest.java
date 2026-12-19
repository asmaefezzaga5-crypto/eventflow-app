package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.when;

import com.eventflow.domain.Role;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.ProfilInput;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.UtilisateurRepository;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class ProfilServiceTest {

    @Mock
    private UtilisateurRepository utilisateurs;

    private ProfilService service;
    private Utilisateur utilisateur;

    @BeforeEach
    void preparer() {
        service = new ProfilService(utilisateurs);
        utilisateur = new Utilisateur();
        utilisateur.setId(1L);
        utilisateur.setNom("Ilham");
        utilisateur.setRole(Role.PARTICIPANT);
        utilisateur.setVille("Tetouan");
        lenient().when(utilisateurs.findById(1L)).thenReturn(Optional.of(utilisateur));
        lenient().when(utilisateurs.save(any(Utilisateur.class))).thenAnswer(inv -> inv.getArgument(0));
    }

    @Test
    void les_champs_fournis_sont_modifies_et_les_autres_restent_inchanges() {
        Utilisateur u = service.modifier(utilisateur,
                new ProfilInput("  Ilham B.  ", null, null, "Etudiante en MQL", null));

        assertEquals("Ilham B.", u.getNom());
        assertEquals("Tetouan", u.getVille());
        assertEquals("Etudiante en MQL", u.getBio());
    }

    @Test
    void une_chaine_vide_efface_le_champ() {
        Utilisateur u = service.modifier(utilisateur, new ProfilInput(null, null, "   ", null, null));

        assertNull(u.getVille());
    }

    @Test
    void un_nom_vide_est_refuse() {
        assertThrows(ApiException.class,
                () -> service.modifier(utilisateur, new ProfilInput("  ", null, null, null, null)));
    }

    @Test
    void une_bio_trop_longue_est_refusee() {
        String bio = "x".repeat(ProfilService.LONGUEUR_MAX_BIO + 1);

        assertThrows(ApiException.class,
                () -> service.modifier(utilisateur, new ProfilInput(null, null, null, bio, null)));
    }

    @Test
    void les_centres_d_interet_sont_nettoyes_sans_doublons() {
        Utilisateur u = service.modifier(utilisateur, new ProfilInput(null, null, null, null,
                List.of(" Sport ", "sport", "Musique", "", "Tech, IA")));

        assertEquals(List.of("Sport", "Musique", "Tech  IA"), ProfilService.decouper(u.getCentresInteretCsv()));
    }

    @Test
    void une_liste_vide_efface_les_centres_d_interet() {
        utilisateur.setCentresInteretCsv("Sport,Musique");

        Utilisateur u = service.modifier(utilisateur, new ProfilInput(null, null, null, null, List.of()));

        assertEquals(List.of(), ProfilService.decouper(u.getCentresInteretCsv()));
    }

    @Test
    void plus_de_dix_centres_d_interet_sont_refuses() {
        List<String> trop = new ArrayList<>();
        for (int i = 0; i <= ProfilService.MAX_CENTRES; i++) {
            trop.add("centre" + i);
        }

        assertThrows(ApiException.class,
                () -> service.modifier(utilisateur, new ProfilInput(null, null, null, null, trop)));
    }

    @Test
    void utilisateur_inconnu_leve_une_erreur() {
        when(utilisateurs.findById(2L)).thenReturn(Optional.empty());
        Utilisateur inconnu = new Utilisateur();
        inconnu.setId(2L);

        assertThrows(ApiException.class,
                () -> service.modifier(inconnu, new ProfilInput("A", null, null, null, null)));
    }

    @Test
    void decouper_gere_les_valeurs_absentes() {
        assertEquals(List.of(), ProfilService.decouper(null));
        assertEquals(List.of(), ProfilService.decouper(" "));
        assertEquals(List.of("a", "b"), ProfilService.decouper("a, b"));
    }
}
