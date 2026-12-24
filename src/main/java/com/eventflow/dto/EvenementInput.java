package com.eventflow.dto;

public record EvenementInput(
        String titre,
        String description,
        Long categorieId,
        String dateDebut,
        String dateFin,
        String adresse,
        String ville,
        Double latitude,
        Double longitude,
        Integer capacite,
        String image,
        Boolean placesNumerotees,
        Integer nbRangees,
        Integer nbColonnes) {
}
