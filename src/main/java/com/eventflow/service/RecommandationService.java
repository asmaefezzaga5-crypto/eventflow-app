package com.eventflow.service;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.Favori;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.FavoriRepository;
import com.eventflow.repository.ReservationRepository;
import java.text.Normalizer;
import java.time.LocalDateTime;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Recommandations personnalisees (BF-08) : les evenements a venir sont classes selon les centres
 * d'interet du profil, la ville et les categories deja mises en favoris.
 */
@Service
public class RecommandationService {

    public static final int LIMITE_MAX = 30;

    static final int POINTS_CATEGORIE = 3;
    static final int POINTS_TEXTE = 2;
    static final int POINTS_FAVORIS = 2;
    static final int POINTS_VILLE = 1;

    private final EvenementRepository evenements;
    private final ReservationRepository reservations;
    private final FavoriRepository favoris;

    public RecommandationService(EvenementRepository evenements,
                                 ReservationRepository reservations,
                                 FavoriRepository favoris) {
        this.evenements = evenements;
        this.reservations = reservations;
        this.favoris = favoris;
    }

    @Transactional(readOnly = true)
    public List<Evenement> recommander(Utilisateur utilisateur, int limite) {
        int n = Math.max(1, Math.min(limite, LIMITE_MAX));
        LocalDateTime maintenant = LocalDateTime.now();

        List<Evenement> candidats = evenements.findAll((racine, requete, cb) -> cb.and(
                cb.equal(racine.get("statut"), StatutEvenement.APPROUVE),
                cb.greaterThan(racine.get("dateDebut"), maintenant)));

        Set<Long> dejaReserves = new HashSet<>();
        for (Reservation r : reservations.findByParticipantOrderByDateReservationDesc(utilisateur)) {
            if (r.getStatut() == StatutReservation.CONFIRMEE) {
                dejaReserves.add(r.getEvenement().getId());
            }
        }

        Set<Long> categoriesFavorites = new HashSet<>();
        for (Favori f : favoris.findByUtilisateurOrderByDateAjoutDesc(utilisateur)) {
            if (f.getEvenement().getCategorie() != null) {
                categoriesFavorites.add(f.getEvenement().getCategorie().getId());
            }
        }

        List<String> interets = ProfilService.decouper(utilisateur.getCentresInteretCsv()).stream()
                .map(RecommandationService::normaliser)
                .filter(s -> !s.isEmpty())
                .toList();
        String ville = normaliser(utilisateur.getVille());

        return candidats.stream()
                .filter(e -> !dejaReserves.contains(e.getId()))
                .filter(e -> e.getPlacesDisponibles() > 0)
                .map(e -> new Classe(e, score(e, interets, ville, categoriesFavorites)))
                .sorted(Comparator.comparingInt(Classe::score).reversed()
                        .thenComparing(c -> c.evenement().getDateDebut()))
                .limit(n)
                .map(Classe::evenement)
                .toList();
    }

    private static int pointsInteret(String interet, String categorie, String texte) {
        if (!categorie.isEmpty() && (categorie.contains(interet) || interet.contains(categorie))) {
            return POINTS_CATEGORIE;
        }
        return texte.contains(interet) ? POINTS_TEXTE : 0;
    }

    static int score(Evenement e, List<String> interets, String ville, Set<Long> categoriesFavorites) {
        String categorie = e.getCategorie() == null ? "" : normaliser(e.getCategorie().getNom());
        String texte = normaliser(e.getTitre() + " " + (e.getDescription() == null ? "" : e.getDescription()));

        int points = 0;
        for (String interet : interets) {
            points += pointsInteret(interet, categorie, texte);
        }
        if (!ville.isEmpty() && ville.equals(normaliser(e.getVille()))) {
            points += POINTS_VILLE;
        }
        if (e.getCategorie() != null && categoriesFavorites.contains(e.getCategorie().getId())) {
            points += POINTS_FAVORIS;
        }
        return points;
    }

    /** Minuscules sans accents, pour comparer "Musique" et "musique", "Tétouan" et "tetouan". */
    static String normaliser(String valeur) {
        if (valeur == null) {
            return "";
        }
        return Normalizer.normalize(valeur, Normalizer.Form.NFD)
                .replaceAll("\\p{M}", "")
                .toLowerCase(Locale.ROOT)
                .trim();
    }

    private record Classe(Evenement evenement, int score) {
    }
}
