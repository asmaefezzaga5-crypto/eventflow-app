package com.eventflow.controller;

import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.AuthPayload;
import com.eventflow.dto.InscriptionInput;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.AuthService;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class AuthController {

    private final AuthService authService;
    private final CurrentUserService currentUser;

    public AuthController(AuthService authService, CurrentUserService currentUser) {
        this.authService = authService;
        this.currentUser = currentUser;
    }

    @MutationMapping
    public AuthPayload sInscrire(@Argument InscriptionInput input) {
        return authService.sInscrire(input);
    }

    @MutationMapping
    public AuthPayload connecter(@Argument String email, @Argument String motDePasse) {
        return authService.connecter(email, motDePasse);
    }

    @QueryMapping
    @PreAuthorize("isAuthenticated()")
    public Utilisateur me() {
        return currentUser.utilisateurRequis();
    }
}
