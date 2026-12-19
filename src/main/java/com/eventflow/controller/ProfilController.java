package com.eventflow.controller;

import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.ProfilInput;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.ProfilService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.SchemaMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class ProfilController {

    private final ProfilService profilService;
    private final CurrentUserService currentUser;

    public ProfilController(ProfilService profilService, CurrentUserService currentUser) {
        this.profilService = profilService;
        this.currentUser = currentUser;
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public Utilisateur modifierProfil(@Argument ProfilInput input) {
        return profilService.modifier(currentUser.utilisateurRequis(), input);
    }

    @SchemaMapping(typeName = "Utilisateur", field = "centresInteret")
    public List<String> centresInteret(Utilisateur utilisateur) {
        return ProfilService.decouper(utilisateur.getCentresInteretCsv());
    }
}
