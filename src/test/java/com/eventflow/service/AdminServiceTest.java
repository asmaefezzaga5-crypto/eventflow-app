package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.eventflow.domain.Categorie;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutConnexion;
import com.eventflow.domain.StatutUtilisateur;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.StatistiquesPlateforme;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.CategorieRepository;
import com.eventflow.repository.ConnexionRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import com.eventflow.repository.UtilisateurRepository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.jpa.domain.Specification;

@ExtendWith(MockitoExtension.class)
@SuppressWarnings("unchecked")
class AdminServiceTest {

    @Mock
    private UtilisateurRepository utilisateurs;

    @Mock
    private EvenementRepository evenements;

    @Mock
    private CategorieRepository categories;

    @Mock
    private ReservationRepository reservations;

    @Mock
    private ConnexionRepository connexions;

    private AdminService service;
    private Utilisateur admin;

    @BeforeEach
    void preparer() {
        service = new AdminService(utilisateurs, evenements, categories, reservations, connexions,
                org.mockito.Mockito.mock(PlanSalleService.class));
        admin = utilisateur(1L, "Admin", Role.ADMINISTRATEUR);
    }

    private Utilisateur utilisateur(long id, String nom, Role role) {
        Utilisateur u = new Utilisateur();
        u.setId(id);
        u.setNom(nom);
        u.setEmail(nom.toLowerCase() + "@mail.ma");
        u.setRole(role);
        u.setStatut(StatutUtilisateur.ACTIF);
        u.setDateInscription(LocalDateTime.now().minusDays(id));
        return u;
    }

    private Categorie categorie(long id, String nom) {
        Categorie c = new Categorie();
        c.setId(id);
        c.setNom(nom);
        return c;
    }

    @Test
    void on_ne_peut_pas_modifier_son_propre_compte() {
        assertThrows(ApiException.class, () -> service.changerStatut(admin, 1L, StatutUtilisateur.SUSPENDU));
        assertThrows(ApiException.class, () -> service.changerRole(admin, 1L, Role.PARTICIPANT));
    }

    @Test
    void on_ne_suspend_pas_un_administrateur() {
        Utilisateur autreAdmin = utilisateur(2L, "Autre", Role.ADMINISTRATEUR);
        when(utilisateurs.findById(2L)).thenReturn(Optional.of(autreAdmin));

        assertThrows(ApiException.class, () -> service.changerStatut(admin, 2L, StatutUtilisateur.SUSPENDU));
    }

    @Test
    void suspend_puis_reactive_un_participant() {
        Utilisateur p = utilisateur(2L, "Sara", Role.PARTICIPANT);
        when(utilisateurs.findById(2L)).thenReturn(Optional.of(p));
        when(utilisateurs.save(any(Utilisateur.class))).thenAnswer(inv -> inv.getArgument(0));

        assertEquals(StatutUtilisateur.SUSPENDU,
                service.changerStatut(admin, 2L, StatutUtilisateur.SUSPENDU).getStatut());
        assertEquals(StatutUtilisateur.ACTIF,
                service.changerStatut(admin, 2L, StatutUtilisateur.ACTIF).getStatut());
    }

    @Test
    void change_le_role() {
        Utilisateur p = utilisateur(2L, "Sara", Role.PARTICIPANT);
        when(utilisateurs.findById(2L)).thenReturn(Optional.of(p));
        when(utilisateurs.save(any(Utilisateur.class))).thenAnswer(inv -> inv.getArgument(0));

        assertEquals(Role.ORGANISATEUR, service.changerRole(admin, 2L, Role.ORGANISATEUR).getRole());
        assertThrows(ApiException.class, () -> service.changerRole(admin, 2L, null));
    }

    @Test
    void la_recherche_ignore_accents_et_majuscules() {
        Utilisateur a = utilisateur(2L, "Hélène", Role.PARTICIPANT);
        Utilisateur b = utilisateur(3L, "Karim", Role.PARTICIPANT);
        when(utilisateurs.findAll()).thenReturn(List.of(a, b));

        List<Utilisateur> r = service.lister("HELENE");

        assertEquals(1, r.size());
        assertEquals(2L, r.get(0).getId());
    }

    @Test
    void sans_recherche_tout_est_retourne_du_plus_recent_au_plus_ancien() {
        Utilisateur recent = utilisateur(1L, "Recent", Role.PARTICIPANT);
        Utilisateur ancien = utilisateur(9L, "Ancien", Role.PARTICIPANT);
        when(utilisateurs.findAll()).thenReturn(List.of(ancien, recent));

        assertEquals(1L, service.lister(null).get(0).getId());
    }

    @Test
    void creer_categorie_refuse_nom_vide_et_doublon() {
        when(categories.findAll()).thenReturn(List.of(categorie(1L, "Musique")));

        assertThrows(ApiException.class, () -> service.creerCategorie("   ", null));
        assertThrows(ApiException.class, () -> service.creerCategorie(" musique ", null));
        verify(categories, never()).save(any(Categorie.class));
    }

    @Test
    void creer_categorie_nettoie_les_champs() {
        when(categories.findAll()).thenReturn(List.of());
        when(categories.save(any(Categorie.class))).thenAnswer(inv -> inv.getArgument(0));

        Categorie c = service.creerCategorie("  Cinema ", "   ");

        assertEquals("Cinema", c.getNom());
        assertNull(c.getDescription());
    }

    @Test
    void supprimer_categorie_utilisee_est_refuse() {
        Categorie c = categorie(1L, "Sport");
        when(categories.findById(1L)).thenReturn(Optional.of(c));
        when(evenements.count(any(Specification.class))).thenReturn(2L);

        assertThrows(ApiException.class, () -> service.supprimerCategorie(1L));
        verify(categories, never()).delete(any(Categorie.class));
    }

    @Test
    void supprimer_categorie_libre() {
        Categorie c = categorie(1L, "Sport");
        when(categories.findById(1L)).thenReturn(Optional.of(c));
        when(evenements.count(any(Specification.class))).thenReturn(0L);

        service.supprimerCategorie(1L);

        verify(categories).delete(c);
    }

    @Test
    void supprimer_evenement_avec_reservations_est_refuse() {
        Evenement e = new Evenement();
        e.setId(5L);
        when(evenements.findById(5L)).thenReturn(Optional.of(e));
        when(reservations.existsByEvenement(e)).thenReturn(true);

        assertThrows(ApiException.class, () -> service.supprimerEvenement(5L));
        verify(evenements, never()).delete(any(Evenement.class));
    }

    @Test
    void supprimer_evenement_sans_reservation() {
        Evenement e = new Evenement();
        e.setId(5L);
        when(evenements.findById(5L)).thenReturn(Optional.of(e));
        when(reservations.existsByEvenement(e)).thenReturn(false);

        service.supprimerEvenement(5L);

        verify(evenements).delete(e);
    }

    @Test
    void statistiques_globales() {
        when(utilisateurs.findAll()).thenReturn(List.of(
                admin,
                utilisateur(2L, "Orga", Role.ORGANISATEUR),
                utilisateur(3L, "Sara", Role.PARTICIPANT)));
        when(evenements.count(any(Specification.class))).thenReturn(2L);
        when(evenements.count()).thenReturn(7L);
        when(reservations.count()).thenReturn(11L);
        when(connexions.countByStatut(StatutConnexion.ACCEPTEE)).thenReturn(4L);

        StatistiquesPlateforme s = service.statistiques();

        assertEquals(3, s.nbUtilisateurs());
        assertEquals(1, s.nbOrganisateurs());
        assertEquals(7, s.nbEvenements());
        assertEquals(2, s.nbEvenementsEnAttente());
        assertEquals(11, s.nbReservations());
        assertEquals(4, s.nbConnexions());
    }
}
