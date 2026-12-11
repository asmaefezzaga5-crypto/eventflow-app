package com.eventflow.service;

import com.eventflow.domain.Role;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.AuthPayload;
import com.eventflow.dto.InscriptionInput;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.UtilisateurRepository;
import com.eventflow.security.JwtService;
import java.util.regex.Pattern;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

/** Inscription (BF-01) et connexion avec jeton JWT (BF-02). */
@Service
public class AuthService {

    private static final Pattern EMAIL = Pattern.compile("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$");
    private static final int LONGUEUR_MIN_MOT_DE_PASSE = 8;

    private final UtilisateurRepository utilisateurs;
    private final PasswordEncoder encodeur;
    private final AuthenticationManager authenticationManager;
    private final JwtService jwtService;

    public AuthService(UtilisateurRepository utilisateurs, PasswordEncoder encodeur,
                       AuthenticationManager authenticationManager, JwtService jwtService) {
        this.utilisateurs = utilisateurs;
        this.encodeur = encodeur;
        this.authenticationManager = authenticationManager;
        this.jwtService = jwtService;
    }

    public AuthPayload sInscrire(InscriptionInput in) {
        if (in.nom() == null || in.nom().isBlank()) {
            throw ApiException.demandeInvalide("Le nom est obligatoire");
        }
        if (in.email() == null || !EMAIL.matcher(in.email().trim()).matches()) {
            throw ApiException.demandeInvalide("Adresse e-mail invalide");
        }
        if (in.motDePasse() == null || in.motDePasse().length() < LONGUEUR_MIN_MOT_DE_PASSE) {
            throw ApiException.demandeInvalide(
                    "Le mot de passe doit contenir au moins " + LONGUEUR_MIN_MOT_DE_PASSE + " caracteres");
        }
        if (in.role() == null || in.role() == Role.ADMINISTRATEUR) {
            throw ApiException.demandeInvalide("Le role doit etre PARTICIPANT ou ORGANISATEUR");
        }
        String email = in.email().trim().toLowerCase();
        if (utilisateurs.existsByEmail(email)) {
            throw ApiException.demandeInvalide("Cette adresse e-mail est deja utilisee");
        }

        Utilisateur u = new Utilisateur();
        u.setNom(in.nom().trim());
        u.setEmail(email);
        u.setMotDePasseHash(encodeur.encode(in.motDePasse()));
        u.setRole(in.role());
        u.setVille(in.ville());
        u = utilisateurs.save(u);
        return new AuthPayload(jwtService.genererToken(u), u);
    }

    public AuthPayload connecter(String email, String motDePasse) {
        String adresse = email == null ? "" : email.trim().toLowerCase();
        // leve BadCredentialsException ou DisabledException (traitees par GraphQlErrorHandler)
        authenticationManager.authenticate(new UsernamePasswordAuthenticationToken(adresse, motDePasse));
        Utilisateur u = utilisateurs.findByEmail(adresse)
                .orElseThrow(() -> ApiException.introuvable("Utilisateur introuvable"));
        return new AuthPayload(jwtService.genererToken(u), u);
    }
}
