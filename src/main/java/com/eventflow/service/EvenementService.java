package com.eventflow.service;

import com.eventflow.domain.Categorie;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.EvenementFiltre;
import com.eventflow.dto.EvenementInput;
import com.eventflow.dto.PageEvenements;
import com.eventflow.event.EvenementAnnuleEvent;
import com.eventflow.event.PlacesLibereesEvent;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.CategorieRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.EvenementSpecifications;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.time.format.DateTimeParseException;
import java.util.List;
import java.util.Optional;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** CRUD des evenements (BF-26), recherche (BF-06) et moderation (BF-34). */
@Service
public class EvenementService {

    private static final int TAILLE_MAX = 50;

    private final EvenementRepository evenements;
    private final CategorieRepository categories;
    private final ReservationRepository reservations;
    private final ApplicationEventPublisher publisher;

    public EvenementService(EvenementRepository evenements, CategorieRepository categories,
                            ReservationRepository reservations, ApplicationEventPublisher publisher) {
        this.evenements = evenements;
        this.categories = categories;
        this.reservations = reservations;
        this.publisher = publisher;
    }

    @Transactional
    public Evenement creer(EvenementInput in, Utilisateur organisateur) {
        LocalDateTime debut = parserDate(in.dateDebut(), "dateDebut");
        LocalDateTime fin = parserDate(in.dateFin(), "dateFin");
        verifierChampsEtDates(in, debut, fin);
        if (debut.isBefore(LocalDateTime.now())) {
            throw ApiException.demandeInvalide("La date de debut doit etre dans le futur");
        }

        Evenement e = new Evenement();
        appliquer(e, in, debut, fin);
        e.setCapacite(in.capacite());
        e.setPlacesDisponibles(in.capacite());
        e.setOrganisateur(organisateur);
        e.setStatut(StatutEvenement.EN_ATTENTE);
        return evenements.save(e);
    }

    @Transactional
    public Evenement modifier(Long id, EvenementInput in, Utilisateur utilisateur) {
        Evenement e = charger(id);
        verifierProprietaire(e, utilisateur);
        if (e.getStatut() == StatutEvenement.ANNULE || e.getStatut() == StatutEvenement.TERMINE) {
            throw ApiException.demandeInvalide("Un evenement annule ou termine ne peut plus etre modifie");
        }
        LocalDateTime debut = parserDate(in.dateDebut(), "dateDebut");
        LocalDateTime fin = parserDate(in.dateFin(), "dateFin");
        verifierChampsEtDates(in, debut, fin);

        int placesAvant = e.getPlacesDisponibles();
        int placesReservees = e.getCapacite() - e.getPlacesDisponibles();
        if (in.capacite() < placesReservees) {
            throw ApiException.demandeInvalide(
                    "La capacite ne peut pas etre inferieure aux places deja reservees (" + placesReservees + ")");
        }
        appliquer(e, in, debut, fin);
        e.setCapacite(in.capacite());
        e.setPlacesDisponibles(in.capacite() - placesReservees);
        Evenement sauve = evenements.save(e);
        if (sauve.getPlacesDisponibles() > placesAvant) {
            // capacite augmentee : la liste d'attente peut avancer
            publisher.publishEvent(new PlacesLibereesEvent(sauve.getId()));
        }
        return sauve;
    }

    @Transactional
    public boolean supprimer(Long id, Utilisateur utilisateur) {
        Evenement e = charger(id);
        verifierProprietaire(e, utilisateur);
        if (reservations.existsByEvenement(e)) {
            throw ApiException.demandeInvalide(
                    "Suppression impossible : des reservations existent. Annulez l'evenement a la place.");
        }
        evenements.delete(e);
        return true;
    }

    @Transactional
    public Evenement annuler(Long id, Utilisateur utilisateur) {
        Evenement e = charger(id);
        verifierProprietaire(e, utilisateur);
        if (e.getStatut() == StatutEvenement.ANNULE || e.getStatut() == StatutEvenement.TERMINE) {
            throw ApiException.demandeInvalide("Cet evenement est deja annule ou termine");
        }
        e.setStatut(StatutEvenement.ANNULE);
        Evenement annule = evenements.save(e);
        // reservations annulees et participants prevenus apres la validation de la transaction
        publisher.publishEvent(new EvenementAnnuleEvent(annule.getId()));
        return annule;
    }

    @Transactional
    public Evenement moderer(Long id, StatutEvenement nouveauStatut) {
        if (nouveauStatut != StatutEvenement.APPROUVE && nouveauStatut != StatutEvenement.MASQUE) {
            throw ApiException.demandeInvalide("La moderation accepte uniquement APPROUVE ou MASQUE");
        }
        Evenement e = charger(id);
        if (e.getStatut() == StatutEvenement.ANNULE || e.getStatut() == StatutEvenement.TERMINE) {
            throw ApiException.demandeInvalide("Un evenement annule ou termine ne peut pas etre modere");
        }
        e.setStatut(nouveauStatut);
        return evenements.save(e);
    }

    @Transactional(readOnly = true)
    public PageEvenements rechercher(EvenementFiltre filtre, int page, int taille) {
        int pageValide = Math.max(page, 0);
        int tailleValide = Math.min(Math.max(taille, 1), TAILLE_MAX);

        Specification<Evenement> spec = Specification.where(EvenementSpecifications.avecStatut(StatutEvenement.APPROUVE));
        if (filtre != null) {
            LocalDateTime aPartirDe = (filtre.aPartirDe() == null || filtre.aPartirDe().isBlank())
                    ? null : parserDate(filtre.aPartirDe(), "aPartirDe");
            spec = spec.and(EvenementSpecifications.motCle(filtre.motCle()))
                    .and(EvenementSpecifications.categorie(filtre.categorieId()))
                    .and(EvenementSpecifications.ville(filtre.ville()))
                    .and(EvenementSpecifications.debutApres(aPartirDe));
        }
        Page<Evenement> resultat = evenements.findAll(
                spec, PageRequest.of(pageValide, tailleValide, Sort.by("dateDebut").ascending()));
        return new PageEvenements(resultat.getContent(), pageValide,
                (int) resultat.getTotalElements(), resultat.getTotalPages());
    }

    @Transactional(readOnly = true)
    public Evenement consulter(Long id, Optional<Utilisateur> utilisateur) {
        Evenement e = charger(id);
        if (e.getStatut() == StatutEvenement.APPROUVE) {
            return e;
        }
        boolean autorise = utilisateur.isPresent()
                && (utilisateur.get().getRole() == Role.ADMINISTRATEUR
                || estProprietaire(e, utilisateur.get()));
        if (!autorise) {
            throw ApiException.introuvable("Evenement introuvable");
        }
        return e;
    }

    @Transactional(readOnly = true)
    public List<Evenement> mesEvenements(Utilisateur organisateur) {
        return evenements.findByOrganisateurOrderByDateDebutAsc(organisateur);
    }

    // ---------- utilitaires ----------

    private Evenement charger(Long id) {
        return evenements.findById(id).orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
    }

    private boolean estProprietaire(Evenement e, Utilisateur u) {
        return e.getOrganisateur().getId() != null && e.getOrganisateur().getId().equals(u.getId());
    }

    private void verifierProprietaire(Evenement e, Utilisateur u) {
        if (!estProprietaire(e, u)) {
            throw ApiException.interdit("Seul l'organisateur de l'evenement peut effectuer cette action");
        }
    }

    private void verifierChampsEtDates(EvenementInput in, LocalDateTime debut, LocalDateTime fin) {
        if (in.titre() == null || in.titre().isBlank()) {
            throw ApiException.demandeInvalide("Le titre est obligatoire");
        }
        if (in.capacite() == null || in.capacite() < 1) {
            throw ApiException.demandeInvalide("La capacite doit etre superieure ou egale a 1");
        }
        if (!fin.isAfter(debut)) {
            throw ApiException.demandeInvalide("La date de fin doit etre posterieure a la date de debut");
        }
    }

    private void appliquer(Evenement e, EvenementInput in, LocalDateTime debut, LocalDateTime fin) {
        Categorie categorie = categories.findById(in.categorieId())
                .orElseThrow(() -> ApiException.demandeInvalide("Categorie inconnue"));
        e.setTitre(in.titre().trim());
        e.setDescription(in.description());
        e.setCategorie(categorie);
        e.setDateDebut(debut);
        e.setDateFin(fin);
        e.setAdresse(in.adresse());
        e.setVille(in.ville());
        e.setLatitude(in.latitude());
        e.setLongitude(in.longitude());
        e.setImage(in.image());
        e.setPlacesNumerotees(Boolean.TRUE.equals(in.placesNumerotees()));
    }

    private LocalDateTime parserDate(String valeur, String champ) {
        if (valeur == null || valeur.isBlank()) {
            throw ApiException.demandeInvalide("Le champ " + champ + " est obligatoire");
        }
        try {
            return LocalDateTime.parse(valeur.trim());
        } catch (DateTimeParseException ex) {
            throw ApiException.demandeInvalide(
                    "Format de date invalide pour " + champ + " (attendu : 2026-12-20T18:30:00)");
        }
    }
}
