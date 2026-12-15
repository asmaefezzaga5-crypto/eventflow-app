package com.eventflow.dto;

public record StatistiquesEvenement(int capacite, int nbInscrits, int nbPresents, int placesRestantes,
                                    double tauxRemplissage, double tauxParticipation, int nbListeAttente) {
}
