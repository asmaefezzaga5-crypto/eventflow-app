package com.eventflow.service;

import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.ProfilInput;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.UtilisateurRepository;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.TreeSet;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Gestion du profil et des centres d'interet (BF-04). */
@Service
public class ProfilService {

    static final int MAX_CENTRES = 10;
    static final int LONGUEUR_MAX_CENTRE = 40;
    static final int LONGUEUR_MAX_BIO = 500;

    private final UtilisateurRepository utilisateurs;

    public ProfilService(UtilisateurRepository utilisateurs) {
        this.utilisateurs = utilisateurs;
    }

    @Transactional
    public Utilisateur modifier(Utilisateur courant, ProfilInput in) {
        Utilisateur u = utilisateurs.findById(courant.getId())
                .orElseThrow(() -> ApiException.introuvable("Utilisateur introuvable"));

        if (in.nom() != null) {
            if (in.nom().isBlank()) {
                throw ApiException.demandeInvalide("Le nom ne peut pas etre vide");
            }
            u.setNom(in.nom().trim());
        }
        if (in.ville() != null) {
            u.setVille(videEnNull(in.ville()));
        }
        if (in.photo() != null) {
            u.setPhoto(videEnNull(in.photo()));
        }
        if (in.bio() != null) {
            String bio = in.bio().trim();
            if (bio.length() > LONGUEUR_MAX_BIO) {
                throw ApiException.demandeInvalide(
                        "La bio ne doit pas depasser " + LONGUEUR_MAX_BIO + " caracteres");
            }
            u.setBio(bio.isEmpty() ? null : bio);
        }
        if (in.centresInteret() != null) {
            u.setCentresInteretCsv(String.join(",", normaliser(in.centresInteret())));
        }
        return utilisateurs.save(u);
    }

    /** Nettoie la liste : espaces retires, doublons (sans tenir compte de la casse) et vides supprimes. */
    static List<String> normaliser(List<String> brut) {
        Set<String> vus = new TreeSet<>();
        List<String> resultat = new ArrayList<>();
        for (String element : brut) {
            if (element == null) {
                continue;
            }
            String centre = element.replace(',', ' ').trim();
            if (centre.isEmpty()) {
                continue;
            }
            if (centre.length() > LONGUEUR_MAX_CENTRE) {
                throw ApiException.demandeInvalide(
                        "Un centre d'interet ne doit pas depasser " + LONGUEUR_MAX_CENTRE + " caracteres");
            }
            if (vus.add(centre.toLowerCase(Locale.ROOT))) {
                resultat.add(centre);
            }
        }
        if (resultat.size() > MAX_CENTRES) {
            throw ApiException.demandeInvalide("Maximum " + MAX_CENTRES + " centres d'interet");
        }
        return resultat;
    }

    /** Transforme la valeur stockee en liste (vide si rien). */
    public static List<String> decouper(String csv) {
        if (csv == null || csv.isBlank()) {
            return List.of();
        }
        return Arrays.stream(csv.split(",")).map(String::trim).filter(s -> !s.isEmpty()).toList();
    }

    private static String videEnNull(String valeur) {
        String v = valeur.trim();
        return v.isEmpty() ? null : v;
    }
}
