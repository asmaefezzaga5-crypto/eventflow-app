package com.eventflow.domain;

public enum TypeRapport {
    GENERAL("Rapport général", false),
    PARTICIPANTS("Rapport des participants", true),
    FREQUENTATION("Rapport de fréquentation", false),
    LISTE_ATTENTE("Rapport de la liste d'attente", true),
    GLOBAL("Rapport global de la plateforme", false);

    private final String libelle;
    private final boolean nominatif;

    TypeRapport(String libelle, boolean nominatif) {
        this.libelle = libelle;
        this.nominatif = nominatif;
    }

    public String libelle() {
        return libelle;
    }

    /** Contient des noms de participants : reserve au proprietaire de l'evenement. */
    public boolean nominatif() {
        return nominatif;
    }
}
