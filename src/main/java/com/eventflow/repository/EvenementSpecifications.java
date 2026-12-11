package com.eventflow.repository;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.StatutEvenement;
import java.time.LocalDateTime;
import org.springframework.data.jpa.domain.Specification;

/** Criteres de recherche combinables pour les evenements (BF-06). */
public final class EvenementSpecifications {

    private EvenementSpecifications() {
    }

    public static Specification<Evenement> avecStatut(StatutEvenement statut) {
        return (root, query, cb) -> cb.equal(root.get("statut"), statut);
    }

    public static Specification<Evenement> motCle(String motCle) {
        if (motCle == null || motCle.isBlank()) {
            return null;
        }
        String motif = "%" + motCle.trim().toLowerCase() + "%";
        return (root, query, cb) -> cb.or(
                cb.like(cb.lower(root.get("titre")), motif),
                cb.like(cb.lower(root.get("description")), motif));
    }

    public static Specification<Evenement> categorie(Long categorieId) {
        if (categorieId == null) {
            return null;
        }
        return (root, query, cb) -> cb.equal(root.get("categorie").get("id"), categorieId);
    }

    public static Specification<Evenement> ville(String ville) {
        if (ville == null || ville.isBlank()) {
            return null;
        }
        String valeur = ville.trim().toLowerCase();
        return (root, query, cb) -> cb.equal(cb.lower(root.get("ville")), valeur);
    }

    public static Specification<Evenement> debutApres(LocalDateTime date) {
        if (date == null) {
            return null;
        }
        return (root, query, cb) -> cb.greaterThanOrEqualTo(root.get("dateDebut"), date);
    }
}
