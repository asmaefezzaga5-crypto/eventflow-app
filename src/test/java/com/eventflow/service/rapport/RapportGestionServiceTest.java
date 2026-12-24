package com.eventflow.service.rapport;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.Rapport;
import com.eventflow.domain.Role;
import com.eventflow.domain.TypeRapport;
import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.RapportRepository;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

class RapportGestionServiceTest {

    @TempDir
    Path dossier;

    private final RapportRepository rapports = mock(RapportRepository.class);
    private final EvenementRepository evenements = mock(EvenementRepository.class);
    private final ContenuRapportService contenus = mock(ContenuRapportService.class);
    private final MoteurPdf moteur = mock(MoteurPdf.class);
    private final Utilisateur orga = utilisateur(1L, Role.ORGANISATEUR);
    private final Utilisateur autre = utilisateur(2L, Role.ORGANISATEUR);
    private final Utilisateur admin = utilisateur(3L, Role.ADMINISTRATEUR);
    private final Utilisateur participant = utilisateur(4L, Role.PARTICIPANT);
    private RapportGestionService service;

    @BeforeEach
    void preparer() {
        Evenement e = new Evenement();
        e.setId(10L);
        e.setTitre("Conférence IA");
        e.setOrganisateur(orga);
        when(evenements.findById(10L)).thenReturn(Optional.of(e));
        when(moteur.generer(any())).thenReturn("%PDF".getBytes());
        when(rapports.save(any(Rapport.class))).thenAnswer(i -> i.getArgument(0));
        service = new RapportGestionService(rapports, evenements, contenus, moteur,
                new StockageRapports(dossier.toString()));
    }

    @Test
    void le_proprietaire_genere_et_relit_le_fichier() {
        Rapport r = service.generer(10L, TypeRapport.PARTICIPANTS, orga);

        assertTrue(r.getNomFichier().startsWith("rapport-participants-conference-ia-"));
        assertArrayEquals("%PDF".getBytes(), service.fichier(r));
    }

    @Test
    void les_acces_non_autorises_sont_refuses() {
        assertThrows(ApiException.class, () -> service.generer(10L, TypeRapport.GENERAL, autre));
        assertThrows(ApiException.class, () -> service.generer(10L, TypeRapport.GENERAL, participant));
        assertThrows(ApiException.class, () -> service.generer(10L, TypeRapport.PARTICIPANTS, admin));
        assertThrows(ApiException.class,
                () -> service.genererGlobal(LocalDate.now(), LocalDate.now(), orga));
    }

    @Test
    void l_historique_est_filtre_selon_le_demandeur() {
        Rapport r = service.generer(10L, TypeRapport.GENERAL, orga);
        when(rapports.findAllByOrderByDateGenerationDesc()).thenReturn(List.of(r));

        assertEquals(1, service.historique(null, orga).size());
        assertEquals(1, service.historique(10L, admin).size());
        assertEquals(0, service.historique(null, autre).size());
        assertEquals(0, service.historique(null, participant).size());
    }

    @Test
    void rapport_global_reserve_a_l_administrateur_avec_periode_coherente() {
        Rapport r = service.genererGlobal(LocalDate.of(2026, 1, 1), LocalDate.of(2026, 12, 31), admin);

        assertEquals(TypeRapport.GLOBAL, r.getType());
        assertThrows(ApiException.class,
                () -> service.genererGlobal(LocalDate.of(2026, 2, 1), LocalDate.of(2026, 1, 1), admin));
    }

    @Test
    void fichier_disparu_signale_comme_introuvable() throws IOException {
        Rapport r = service.generer(10L, TypeRapport.GENERAL, orga);
        Files.delete(dossier.resolve(r.getCheminStockage()));

        assertThrows(ApiException.class, () -> service.fichier(r));
    }

    @Test
    void erreur_de_stockage_remontee() throws IOException {
        Path fichier = Files.createFile(dossier.resolve("occupe"));
        StockageRapports stockage = new StockageRapports(fichier.toString());

        assertThrows(UncheckedIOException.class, () -> stockage.enregistrer(new byte[] {1}));
    }

    private static Utilisateur utilisateur(Long id, Role role) {
        Utilisateur u = new Utilisateur();
        u.setId(id);
        u.setRole(role);
        u.setNom("U" + id);
        return u;
    }
}
