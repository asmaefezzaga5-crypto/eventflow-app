package com.eventflow.service;

import com.eventflow.domain.Categorie;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutConnexion;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutUtilisateur;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.StatistiquesPlateforme;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.CategorieRepository;
import com.eventflow.repository.ConnexionRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import com.eventflow.repository.UtilisateurRepository;
import java.text.Normalizer;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Administration : utilisateurs, moderation, categories et activite globale (BF-33 a BF-35). */
@Service
public class AdminService {

    static final int NOM_CATEGORIE_MAX = 100;

    private final UtilisateurRepository utilisateurs;
    private final EvenementRepository evenements;
    private final CategorieRepository categories;
    private final ReservationRepository reservations;
    private final ConnexionRepository connexions;
    private final PlanSalleService planSalles;

    public AdminService(UtilisateurRepository utilisateurs,
                        EvenementRepository evenements,
                        CategorieRepository categories,
                        ReservationRepository reservations,
                        ConnexionRepository connexions,
                        PlanSalleService planSalles) {
        this.utilisateurs = utilisateurs;
        this.evenements = evenements;
        this.categories = categories;
        this.reservations = reservations;
        this.connexions = connexions;
        this.planSalles = planSalles;
    }

    // ------------------------------------------------------------ utilisateurs

    @Transactional(readOnly = true)
    public List<Utilisateur> lister(String recherche) {
        String mot = normaliser(recherche);
        return utilisateurs.findAll().stream()
                .filter(u -> mot.isEmpty()
                        || normaliser(u.getNom()).contains(mot)
                        || normaliser(u.getEmail()).contains(mot))
                .sorted(Comparator.comparing(Utilisateur::getDateInscription).reversed())
                .toList();
    }

    @Transactional
    public Utilisateur changerStatut(Utilisateur admin, Long id, StatutUtilisateur statut) {
        Utilisateur u = modifiable(admin, id);
        if (statut == StatutUtilisateur.SUSPENDU && u.getRole() == Role.ADMINISTRATEUR) {
            throw ApiException.demandeInvalide("Impossible de suspendre un administrateur");
        }
        u.setStatut(statut);
        return utilisateurs.save(u);
    }

    @Transactional
    public Utilisateur changerRole(Utilisateur admin, Long id, Role role) {
        if (role == null) {
            throw ApiException.demandeInvalide("Role obligatoire");
        }
        Utilisateur u = modifiable(admin, id);
        u.setRole(role);
        return utilisateurs.save(u);
    }

    private Utilisateur modifiable(Utilisateur admin, Long id) {
        if (admin.getId().equals(id)) {
            throw ApiException.demandeInvalide("Vous ne pouvez pas modifier votre propre compte");
        }
        return utilisateurs.findById(id).orElseThrow(() -> ApiException.introuvable("Utilisateur introuvable"));
    }

    // -------------------------------------------------------------- moderation

    /** Evenements en attente de validation, les plus anciens d'abord. */
    @Transactional(readOnly = true)
    public List<Evenement> aModerer() {
        return evenements
                .findAll((racine, requete, cb) -> cb.equal(racine.get("statut"), StatutEvenement.EN_ATTENTE))
                .stream()
                .sorted(Comparator.comparing(Evenement::getDateCreation))
                .toList();
    }

    /** Suppression par la moderation : impossible s'il existe des reservations (on masque alors l'evenement). */
    @Transactional
    public boolean supprimerEvenement(Long id) {
        Evenement e = evenements.findById(id).orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        if (reservations.existsByEvenement(e)) {
            throw ApiException.demandeInvalide(
                    "Suppression impossible : des reservations existent. Masquez l'evenement a la place.");
        }
        if (e.isPlacesNumerotees()) {
            // le plan de salle et ses sieges referencent l'evenement : ils partent d'abord
            planSalles.supprimerPlanDe(e.getId());
        }
        evenements.delete(e);
        return true;
    }

    // -------------------------------------------------------------- categories

    @Transactional
    public Categorie creerCategorie(String nom, String description) {
        String n = nom == null ? "" : nom.trim();
        if (n.isEmpty()) {
            throw ApiException.demandeInvalide("Le nom de la categorie est obligatoire");
        }
        if (n.length() > NOM_CATEGORIE_MAX) {
            throw ApiException.demandeInvalide("Nom trop long (" + NOM_CATEGORIE_MAX + " caracteres maximum)");
        }
        boolean existe = categories.findAll().stream()
                .anyMatch(c -> normaliser(c.getNom()).equals(normaliser(n)));
        if (existe) {
            throw ApiException.demandeInvalide("Cette categorie existe deja");
        }
        Categorie c = new Categorie();
        c.setNom(n);
        String d = description == null ? "" : description.trim();
        c.setDescription(d.isEmpty() ? null : d);
        return categories.save(c);
    }

    @Transactional
    public boolean supprimerCategorie(Long id) {
        Categorie c = categories.findById(id).orElseThrow(() -> ApiException.introuvable("Categorie introuvable"));
        long utilisations = evenements.count(
                (racine, requete, cb) -> cb.equal(racine.get("categorie").get("id"), c.getId()));
        if (utilisations > 0) {
            throw ApiException.demandeInvalide(
                    "Categorie utilisee par " + utilisations + " evenement(s) : suppression impossible");
        }
        categories.delete(c);
        return true;
    }

    // ------------------------------------------------------------- statistiques

    @Transactional(readOnly = true)
    public StatistiquesPlateforme statistiques() {
        List<Utilisateur> tous = utilisateurs.findAll();
        int organisateurs = (int) tous.stream().filter(u -> u.getRole() == Role.ORGANISATEUR).count();
        int enAttente = (int) evenements.count(
                (racine, requete, cb) -> cb.equal(racine.get("statut"), StatutEvenement.EN_ATTENTE));
        return new StatistiquesPlateforme(
                tous.size(),
                organisateurs,
                (int) evenements.count(),
                enAttente,
                (int) reservations.count(),
                (int) connexions.countByStatut(StatutConnexion.ACCEPTEE));
    }

    static String normaliser(String valeur) {
        if (valeur == null) {
            return "";
        }
        return Normalizer.normalize(valeur, Normalizer.Form.NFD)
                .replaceAll("\\p{M}", "")
                .toLowerCase(Locale.ROOT)
                .trim();
    }
}
