package com.eventflow.service;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.PlanSalle;
import com.eventflow.domain.Siege;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.PlanSalleRepository;
import com.eventflow.repository.SiegeRepository;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Plan de salle et attribution des sieges (BF-13). Les appels de reservation sont deja serialises par le verrou de l'evenement. */
@Service
public class PlanSalleService {

    public static final int RANGEES_MAX = 26;
    public static final int COLONNES_MAX = 40;

    private final PlanSalleRepository plans;
    private final SiegeRepository sieges;

    public PlanSalleService(PlanSalleRepository plans, SiegeRepository sieges) {
        this.plans = plans;
        this.sieges = sieges;
    }

    @Transactional
    public PlanSalle creerPlan(Evenement evenement, int nbRangees, int nbColonnes) {
        verifierDimensions(nbRangees, nbColonnes);
        PlanSalle plan = new PlanSalle();
        plan.setEvenement(evenement);
        plan.setNbRangees(nbRangees);
        plan.setNbColonnes(nbColonnes);
        plan = plans.save(plan);

        List<Siege> liste = new ArrayList<>();
        for (int r = 0; r < nbRangees; r++) {
            String rangee = String.valueOf((char) ('A' + r));
            for (int numero = 1; numero <= nbColonnes; numero++) {
                Siege s = new Siege();
                s.setPlan(plan);
                s.setRangee(rangee);
                s.setNumero(numero);
                liste.add(s);
            }
        }
        sieges.saveAll(liste);
        return plan;
    }

    public static void verifierDimensions(int nbRangees, int nbColonnes) {
        if (nbRangees < 1 || nbRangees > RANGEES_MAX || nbColonnes < 1 || nbColonnes > COLONNES_MAX) {
            throw ApiException.demandeInvalide("Le plan de salle doit avoir entre 1 et " + RANGEES_MAX
                    + " rangees et entre 1 et " + COLONNES_MAX + " colonnes");
        }
    }

    @Transactional(readOnly = true)
    public Optional<PlanSalle> planDe(Long evenementId) {
        return plans.findByEvenementId(evenementId);
    }

    @Transactional(readOnly = true)
    public List<Siege> sieges(PlanSalle plan) {
        return sieges.findByPlanOrderByRangeeAscNumeroAsc(plan);
    }

    /** Verifie un choix de sieges (nombre exact, sieges de cet evenement, libres) et les retourne dans l'ordre choisi. */
    @Transactional(readOnly = true)
    public List<Siege> verifierChoix(Evenement evenement, List<Long> ids, int nombrePlaces) {
        if (ids.size() != nombrePlaces) {
            throw ApiException.demandeInvalide("Choisissez exactement " + nombrePlaces + " siege(s)");
        }
        Set<Long> distincts = new HashSet<>(ids);
        if (distincts.size() != ids.size()) {
            throw ApiException.demandeInvalide("Un meme siege ne peut pas etre choisi deux fois");
        }
        Map<Long, Siege> parId = new HashMap<>();
        for (Siege s : sieges.findAllById(distincts)) {
            parId.put(s.getId(), s);
        }
        List<Siege> choisis = new ArrayList<>();
        for (Long id : ids) {
            Siege s = parId.get(id);
            if (s == null || !s.getPlan().getEvenement().getId().equals(evenement.getId())) {
                throw ApiException.demandeInvalide("Siege inconnu pour cet evenement");
            }
            if (s.isOccupe()) {
                throw ApiException.demandeInvalide("Le siege " + s.libelle() + " est deja pris");
            }
            choisis.add(s);
        }
        return choisis;
    }

    /** Premiers sieges libres (attribution automatique, par exemple lors d'une promotion depuis la liste d'attente). */
    @Transactional(readOnly = true)
    public List<Siege> premiersLibres(Evenement evenement, int nombrePlaces) {
        PlanSalle plan = plans.findByEvenementId(evenement.getId())
                .orElseThrow(() -> ApiException.introuvable("Plan de salle introuvable"));
        List<Siege> libres = sieges.findByPlanAndOccupeFalseOrderByRangeeAscNumeroAsc(plan);
        if (libres.size() < nombrePlaces) {
            throw ApiException.demandeInvalide("Pas assez de sieges libres");
        }
        return new ArrayList<>(libres.subList(0, nombrePlaces));
    }

    @Transactional
    public void occuper(List<Siege> liste) {
        liste.forEach(s -> s.setOccupe(true));
        sieges.saveAll(liste);
    }

    @Transactional
    public void liberer(List<Siege> liste) {
        liste.forEach(s -> s.setOccupe(false));
        sieges.saveAll(liste);
    }

    /** Supprime le plan de salle et ses sieges (avant la suppression d'un evenement sans reservation). */
    @Transactional
    public void supprimerPlanDe(Long evenementId) {
        plans.findByEvenementId(evenementId).ifPresent(plan -> {
            sieges.deleteAll(sieges.findByPlanOrderByRangeeAscNumeroAsc(plan));
            plans.delete(plan);
        });
    }
}
