package com.eventflow.service;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.BilletResume;
import com.eventflow.dto.HistoriqueValidation;
import com.eventflow.dto.PageReservationsEvenement;
import com.eventflow.dto.PointSerie;
import com.eventflow.dto.ReservationParticipant;
import com.eventflow.dto.StatistiquesDetaillees;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Suivi d'un evenement par son organisateur : participants, statistiques detaillees et historique
 * des validations. Toutes les valeurs sont calculees a partir des donnees reelles.
 *
 * <p>Confidentialite : la liste des participants et l'historique (donnees personnelles) sont reserves
 * au PROPRIETAIRE de l'evenement ; les statistiques agregees restent lisibles par l'administrateur,
 * comme les statistiques existantes. Seul le nom du participant est expose, jamais l'e-mail ni le code QR.
 */
@Service
public class SuiviEvenementService {

    static final int TAILLE_PAGE_MAX = 50;
    static final int HISTORIQUE_MAX = 200;

    private final BilletRepository billets;
    private final EvenementRepository evenements;
    private final ReservationRepository reservations;

    public SuiviEvenementService(BilletRepository billets, EvenementRepository evenements,
                                 ReservationRepository reservations) {
        this.billets = billets;
        this.evenements = evenements;
        this.reservations = reservations;
    }

    @Transactional(readOnly = true)
    public StatistiquesDetaillees statistiquesDetaillees(Long evenementId, Utilisateur demandeur) {
        Evenement e = chargerAutorise(evenementId, demandeur, true);

        int capacite = e.getCapacite();
        int disponibles = e.getPlacesDisponibles();
        int reservees = capacite - disponibles;

        int valides = (int) billets.compter(e, StatutBillet.VALIDE);
        int utilises = (int) billets.compter(e, StatutBillet.UTILISE);
        int annules = (int) billets.compter(e, StatutBillet.ANNULE);
        int expires = (int) billets.compter(e, StatutBillet.EXPIRE);

        boolean termine = e.getStatut() == StatutEvenement.TERMINE
                || (e.getDateFin() != null && e.getDateFin().isBefore(LocalDateTime.now()));
        // Absents : billets non annules jamais scannes, uniquement une fois l'evenement fini.
        int absents = termine ? valides + expires : 0;
        int attendus = valides + utilises + expires;

        return new StatistiquesDetaillees(
                capacite, reservees, disponibles, pourcentage(reservees, capacite),
                (int) reservations.countByEvenementAndStatut(e, StatutReservation.CONFIRMEE),
                (int) reservations.countByEvenementAndStatut(e, StatutReservation.ANNULEE),
                valides, utilises, annules, expires, termine, absents, pourcentage(utilises, attendus),
                reservationsParJour(e), entreesParHeure(e));
    }

    @Transactional(readOnly = true)
    public PageReservationsEvenement reservations(Long evenementId, String recherche, StatutReservation statut,
                                                  int page, int taille, Utilisateur demandeur) {
        Evenement e = chargerAutorise(evenementId, demandeur, false);
        int pageValide = Math.max(page, 0);
        int tailleValide = Math.min(Math.max(taille, 1), TAILLE_PAGE_MAX);
        Collection<StatutReservation> statuts = statut == null
                ? List.of(StatutReservation.CONFIRMEE, StatutReservation.ANNULEE)
                : List.of(statut);
        // Les jokers LIKE saisis par l'utilisateur sont retires : la recherche reste une simple recherche de nom.
        String terme = recherche == null ? "" : recherche.trim().replace("%", "").replace("_", "");

        Page<Reservation> resultat = reservations.rechercherPourEvenement(e, statuts, terme,
                PageRequest.of(pageValide, tailleValide, Sort.by(Sort.Direction.DESC, "dateReservation")));

        List<ReservationParticipant> contenu = new ArrayList<>();
        for (Reservation r : resultat.getContent()) {
            List<BilletResume> resumes = billets.findByReservation(r).stream()
                    .sorted((a, b) -> Long.compare(a.getId(), b.getId()))
                    .map(this::resume)
                    .toList();
            contenu.add(new ReservationParticipant(r.getId(), r.getParticipant().getNom(), r.getNombrePlaces(),
                    r.getStatut(), r.getDateReservation(), resumes));
        }
        return new PageReservationsEvenement(contenu, resultat.getNumber(), resultat.getTotalElements(),
                resultat.getTotalPages());
    }

    @Transactional(readOnly = true)
    public List<HistoriqueValidation> historique(Long evenementId, int limite, Utilisateur demandeur) {
        Evenement e = chargerAutorise(evenementId, demandeur, false);
        int taille = Math.min(Math.max(limite, 1), HISTORIQUE_MAX);
        List<HistoriqueValidation> historique = new ArrayList<>();
        for (Billet b : billets.recentsParEvenementEtStatut(e, StatutBillet.UTILISE, PageRequest.of(0, taille))) {
            historique.add(new HistoriqueValidation(b.getId(), b.getReservation().getParticipant().getNom(),
                    b.getDateValidation(), libelleSiege(b)));
        }
        return historique;
    }

    // ---------- calculs ----------

    /** Places reservees (reservations creees) par jour, confirmees ou annulees ensuite. */
    private List<PointSerie> reservationsParJour(Evenement e) {
        Map<LocalDateTime, Integer> parJour = new TreeMap<>();
        for (Reservation r : reservations.findByEvenementOrderByDateReservationAsc(e)) {
            parJour.merge(r.getDateReservation().toLocalDate().atStartOfDay(), r.getNombrePlaces(), Integer::sum);
        }
        return versPoints(parJour);
    }

    /** Entrees validees par heure (un billet scanne = une entree). */
    private List<PointSerie> entreesParHeure(Evenement e) {
        Map<LocalDateTime, Integer> parHeure = new TreeMap<>();
        for (Billet b : billets.findParEvenementEtStatut(e, StatutBillet.UTILISE)) {
            if (b.getDateValidation() != null) {
                parHeure.merge(b.getDateValidation().truncatedTo(ChronoUnit.HOURS), 1, Integer::sum);
            }
        }
        return versPoints(parHeure);
    }

    private List<PointSerie> versPoints(Map<LocalDateTime, Integer> valeurs) {
        List<PointSerie> points = new ArrayList<>();
        valeurs.forEach((instant, valeur) -> points.add(new PointSerie(instant, valeur)));
        return points;
    }

    private BilletResume resume(Billet b) {
        return new BilletResume(b.getId(), b.getStatut(), b.getDateValidation(), libelleSiege(b));
    }

    private String libelleSiege(Billet b) {
        return b.getSiege() == null ? null : b.getSiege().getRangee() + b.getSiege().getNumero();
    }

    private Evenement chargerAutorise(Long evenementId, Utilisateur demandeur, boolean autoriserAdmin) {
        Evenement e = evenements.findById(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        boolean proprietaire = demandeur.getRole() == Role.ORGANISATEUR
                && e.getOrganisateur().getId().equals(demandeur.getId());
        boolean admin = autoriserAdmin && demandeur.getRole() == Role.ADMINISTRATEUR;
        if (!proprietaire && !admin) {
            throw ApiException.interdit("Ces informations ne sont accessibles qu'a l'organisateur de l'evenement");
        }
        return e;
    }

    private double pourcentage(int partie, int total) {
        if (total <= 0) {
            return 0.0;
        }
        return Math.round(partie * 1000.0 / total) / 10.0;
    }
}
