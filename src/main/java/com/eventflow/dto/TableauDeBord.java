package com.eventflow.dto;

public record TableauDeBord(int nbEvenements, int totalInscrits, int totalPresents,
                            double tauxParticipation, int totalListeAttente) {
}
