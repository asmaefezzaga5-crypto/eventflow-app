package com.eventflow.dto;

import java.util.List;

/** Statistiques completes d'un evenement, calculees cote serveur a partir des donnees reelles. */
public record StatistiquesDetaillees(
        int capacite,
        int placesReservees,
        int placesDisponibles,
        double tauxRemplissage,
        int reservationsConfirmees,
        int reservationsAnnulees,
        int billetsValides,
        int billetsUtilises,
        int billetsAnnules,
        int billetsExpires,
        boolean evenementTermine,
        int participantsAbsents,
        double tauxPresence,
        List<PointSerie> reservationsParJour,
        List<PointSerie> entreesParHeure) {
}
