package com.eventflow.service.rapport;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.Rapport;
import com.eventflow.domain.Role;
import com.eventflow.domain.TypeRapport;
import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.RapportRepository;
import java.text.Normalizer;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Objects;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Generation, historique, telechargement et suppression des rapports, avec controle des droits. */
@Service
public class RapportGestionService {

    static final int JOURS_MAX = 732;

    private final RapportRepository rapports;
    private final EvenementRepository evenements;
    private final ContenuRapportService contenus;
    private final MoteurPdf moteur;
    private final StockageRapports stockage;

    public RapportGestionService(RapportRepository rapports, EvenementRepository evenements,
                                 ContenuRapportService contenus, MoteurPdf moteur, StockageRapports stockage) {
        this.rapports = rapports;
        this.evenements = evenements;
        this.contenus = contenus;
        this.moteur = moteur;
        this.stockage = stockage;
    }

    @Transactional
    public Rapport generer(Long evenementId, TypeRapport type, Utilisateur demandeur) {
        if (type == TypeRapport.GLOBAL) {
            throw ApiException.demandeInvalide("Utilisez la génération du rapport global");
        }
        Evenement e = evenements.findById(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Événement introuvable"));
        boolean admin = demandeur.getRole() == Role.ADMINISTRATEUR && !type.nominatif();
        if (!admin && !proprietaire(e, demandeur)) {
            throw ApiException.interdit("Vous n'avez pas accès à ce rapport");
        }
        Rapport r = new Rapport();
        r.setEvenementId(e.getId());
        r.setEvenementTitre(e.getTitre());
        r.setType(type);
        return enregistrer(r, contenus.pourEvenement(e, type, demandeur), e.getTitre(), demandeur);
    }

    @Transactional
    public Rapport genererGlobal(LocalDate debut, LocalDate fin, Utilisateur demandeur) {
        if (demandeur.getRole() != Role.ADMINISTRATEUR) {
            throw ApiException.interdit("Le rapport global est réservé à l'administrateur");
        }
        if (fin.isBefore(debut) || ChronoUnit.DAYS.between(debut, fin) > JOURS_MAX) {
            throw ApiException.demandeInvalide("Période invalide (deux ans au maximum)");
        }
        Rapport r = new Rapport();
        r.setType(TypeRapport.GLOBAL);
        r.setPeriodeDebut(debut);
        r.setPeriodeFin(fin);
        return enregistrer(r, contenus.global(debut, fin), debut + "-" + fin, demandeur);
    }

    /** Rapports visibles par le demandeur, les plus recents d'abord ; filtre facultatif par evenement. */
    @Transactional(readOnly = true)
    public List<Rapport> historique(Long evenementId, Utilisateur demandeur) {
        return rapports.findAllByOrderByDateGenerationDesc().stream()
                .filter(r -> evenementId == null || Objects.equals(evenementId, r.getEvenementId()))
                .filter(r -> peutAcceder(r, demandeur))
                .toList();
    }

    @Transactional(readOnly = true)
    public Rapport consulter(Long id, Utilisateur demandeur) {
        Rapport r = rapports.findById(id).orElseThrow(() -> ApiException.introuvable("Rapport introuvable"));
        if (!peutAcceder(r, demandeur)) {
            throw ApiException.interdit("Vous n'avez pas accès à ce rapport");
        }
        return r;
    }

    public byte[] fichier(Rapport rapport) {
        return stockage.lire(rapport.getCheminStockage());
    }

    @Transactional
    public void supprimer(Long id, Utilisateur demandeur) {
        Rapport r = consulter(id, demandeur);
        rapports.delete(r);
        stockage.supprimer(r.getCheminStockage());
    }

    private Rapport enregistrer(Rapport r, ContenuRapport contenu, String sujet, Utilisateur auteur) {
        String chemin = stockage.enregistrer(moteur.generer(contenu));
        r.setAuteur(auteur);
        r.setCheminStockage(chemin);
        r.setNomFichier("rapport-" + nettoyer(r.getType().name()) + "-" + nettoyer(sujet) + "-"
                + DateTimeFormatter.ofPattern("yyyyMMdd-HHmm").format(r.getDateGeneration()) + ".pdf");
        try {
            return rapports.save(r);
        } catch (RuntimeException e) {
            stockage.supprimer(chemin);
            throw e;
        }
    }

    private boolean peutAcceder(Rapport r, Utilisateur u) {
        if (u.getRole() == Role.ADMINISTRATEUR) {
            return !r.getType().nominatif();
        }
        return r.getEvenementId() != null
                && evenements.findById(r.getEvenementId()).map(e -> proprietaire(e, u)).orElse(false);
    }

    private static boolean proprietaire(Evenement e, Utilisateur u) {
        return u.getRole() == Role.ORGANISATEUR && e.getOrganisateur().getId().equals(u.getId());
    }

    private static String nettoyer(String texte) {
        String t = Normalizer.normalize(texte, Normalizer.Form.NFD).replaceAll("\\p{M}", "")
                .toLowerCase(java.util.Locale.ROOT).replaceAll("[^a-z0-9]+", "-").replaceAll("^-+|-+$", "");
        return t.length() > 40 ? t.substring(0, 40) : t;
    }
}
