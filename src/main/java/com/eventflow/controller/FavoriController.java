package com.eventflow.controller;

import com.eventflow.domain.Evenement;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.FavoriService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class FavoriController {

    private final FavoriService favoriService;
    private final CurrentUserService currentUser;

    public FavoriController(FavoriService favoriService, CurrentUserService currentUser) {
        this.favoriService = favoriService;
        this.currentUser = currentUser;
    }

    @QueryMapping
    @PreAuthorize("isAuthenticated()")
    public List<Evenement> mesFavoris() {
        return favoriService.lister(currentUser.utilisateurRequis());
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public boolean ajouterAuxFavoris(@Argument Long evenementId) {
        return favoriService.ajouter(currentUser.utilisateurRequis(), evenementId);
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public boolean retirerDesFavoris(@Argument Long evenementId) {
        return favoriService.retirer(currentUser.utilisateurRequis(), evenementId);
    }
}
