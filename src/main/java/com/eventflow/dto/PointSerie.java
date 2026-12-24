package com.eventflow.dto;

import java.time.LocalDateTime;

/** Point d'une courbe : debut de la periode (jour ou heure) et valeur reelle mesuree. */
public record PointSerie(LocalDateTime instant, int valeur) {
}
