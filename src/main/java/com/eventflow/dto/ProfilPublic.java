package com.eventflow.dto;

import java.util.List;

/** Ce qu'un autre utilisateur a le droit de voir : jamais l'e-mail ni le role (BF-19). */
public record ProfilPublic(
        Long id,
        String nom,
        String photo,
        String ville,
        String bio,
        List<String> centresInteret,
        EtatConnexion etat,
        Long connexionId) {
}
