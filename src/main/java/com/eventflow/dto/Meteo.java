package com.eventflow.dto;

/** Prevision meteo d'une journee (BF-09) ; alerte non nulle si les conditions sont defavorables (BF-37). */
public record Meteo(int code, String libelle, double temperatureMin, double temperatureMax,
                    int probabilitePluie, double ventKmh, String alerte) {
}
