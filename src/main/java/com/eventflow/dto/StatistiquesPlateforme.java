package com.eventflow.dto;

/** Activite globale de la plateforme (BF-35). */
public record StatistiquesPlateforme(
        int nbUtilisateurs,
        int nbOrganisateurs,
        int nbEvenements,
        int nbEvenementsEnAttente,
        int nbReservations,
        int nbConnexions) {
}
