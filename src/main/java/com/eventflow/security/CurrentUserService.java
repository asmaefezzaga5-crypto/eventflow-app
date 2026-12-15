package com.eventflow.security;

import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.UtilisateurRepository;
import java.util.Optional;
import org.springframework.graphql.execution.ErrorType;
import org.springframework.security.authentication.AnonymousAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Service;

/** Donne acces a l'utilisateur connecte a partir du contexte de securite. */
@Service
public class CurrentUserService {

    private final UtilisateurRepository utilisateurs;

    public CurrentUserService(UtilisateurRepository utilisateurs) {
        this.utilisateurs = utilisateurs;
    }

    public Optional<Utilisateur> utilisateurCourant() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !auth.isAuthenticated() || auth instanceof AnonymousAuthenticationToken) {
            return Optional.empty();
        }
        return utilisateurs.findByEmail(auth.getName());
    }

    public Utilisateur utilisateurRequis() {
        return utilisateurCourant()
                .orElseThrow(() -> new ApiException(ErrorType.UNAUTHORIZED, "Authentification requise"));
    }
}
