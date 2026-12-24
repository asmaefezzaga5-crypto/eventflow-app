package com.eventflow.service;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutAttente;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.ParticipantEvenement;
import com.eventflow.dto.StatistiquesEvenement;
import com.eventflow.dto.TableauDeBord;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EntreeListeAttenteRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.util.ArrayList;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Tableau de bord de l'organisateur : participants, presences et taux de participation (BF-27 a BF-30). */
@Service
public class StatistiquesService {

    private final BilletRepository billets;
    private final EntreeListeAttenteRepository attente;
    private final EvenementRepository evenements;
    private final ReservationRepository reservations;

    public StatistiquesService(BilletRepository billets, EntreeListeAttenteRepository attente,
                               EvenementRepository evenements, ReservationRepository reservations) {
        this.billets = billets;
        this.attente = attente;
        this.evenements = evenements;
        this.reservations = reservations;
    }

    @Transactional(readOnly = true)
    public StatistiquesEvenement statistiques(Long evenementId, Utilisateur demandeur) {
        return calculer(chargerAutorise(evenementId, demandeur));
    }

    @Transactional(readOnly = true)
    public List<ParticipantEvenement> participants(Long evenementId, Utilisateur demandeur) {
        Evenement evenement = chargerAutorise(evenementId, demandeur);
        List<ParticipantEvenement> resultat = new ArrayList<>();
        for (Reservation r : reservations
                .findByEvenementAndStatutOrderByDateReservationAsc(evenement, StatutReservation.CONFIRMEE)) {
            int presents = (int) billets.findByReservation(r).stream()
                    .filter(b -> b.getStatut() == StatutBillet.UTILISE)
                    .count();
            resultat.add(new ParticipantEvenement(r.getId(), r.getParticipant(), r.getNombrePlaces(),
                    presents, r.getDateReservation()));
        }
        return resultat;
    }

    @Transactional(readOnly = true)
    public TableauDeBord tableauDeBord(Utilisateur organisateur) {
        List<Evenement> mesEvenements = evenements.findByOrganisateurOrderByDateDebutAsc(organisateur);
        int inscrits = 0;
        int presents = 0;
        int enAttente = 0;
        for (Evenement e : mesEvenements) {
            StatistiquesEvenement s = calculer(e);
            inscrits += s.nbInscrits();
            presents += s.nbPresents();
            enAttente += s.nbListeAttente();
        }
        return new TableauDeBord(mesEvenements.size(), inscrits, presents, pourcentage(presents, inscrits), enAttente);
    }

    StatistiquesEvenement calculer(Evenement e) {
        int capacite = e.getCapacite();
        int inscrits = capacite - e.getPlacesDisponibles();
        int presents = (int) billets.compter(e, StatutBillet.UTILISE);
        // demandes ouvertes seulement (EN_ATTENTE ou PROPOSEE) : l'historique ne doit pas gonfler le compteur
        int enAttente = (int) attente.countByEvenementAndStatutIn(
                e, List.of(StatutAttente.EN_ATTENTE, StatutAttente.PROPOSEE));
        return new StatistiquesEvenement(capacite, inscrits, presents, e.getPlacesDisponibles(),
                pourcentage(inscrits, capacite), pourcentage(presents, inscrits), enAttente);
    }

    private Evenement chargerAutorise(Long evenementId, Utilisateur demandeur) {
        Evenement evenement = evenements.findById(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        boolean proprietaire = evenement.getOrganisateur().getId().equals(demandeur.getId());
        if (!proprietaire && demandeur.getRole() != Role.ADMINISTRATEUR) {
            throw ApiException.interdit("Ces statistiques ne sont accessibles qu'a l'organisateur de l'evenement");
        }
        return evenement;
    }

    private double pourcentage(int partie, int total) {
        if (total <= 0) {
            return 0.0;
        }
        return Math.round(partie * 1000.0 / total) / 10.0;
    }
}
