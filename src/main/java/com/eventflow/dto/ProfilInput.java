package com.eventflow.dto;

import java.util.List;

/** Champs modifiables du profil (BF-04). Un champ absent (null) reste inchange ; une chaine vide l'efface. */
public record ProfilInput(String nom, String photo, String ville, String bio, List<String> centresInteret) {
}
