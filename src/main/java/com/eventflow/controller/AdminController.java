package com.eventflow.controller;

import com.eventflow.domain.Categorie;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutUtilisateur;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.StatistiquesPlateforme;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.AdminService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
@PreAuthorize("hasRole('ADMINISTRATEUR')")
public class AdminController {

    private final AdminService admin;
    private final CurrentUserService currentUser;

    public AdminController(AdminService admin, CurrentUserService currentUser) {
        this.admin = admin;
        this.currentUser = currentUser;
    }

    @QueryMapping
    public List<Utilisateur> utilisateurs(@Argument String recherche) {
        return admin.lister(recherche);
    }

    @QueryMapping
    public List<Evenement> evenementsAModerer() {
        return admin.aModerer();
    }

    @QueryMapping
    public StatistiquesPlateforme statistiquesPlateforme() {
        return admin.statistiques();
    }

    @MutationMapping
    public Utilisateur suspendreUtilisateur(@Argument Long id) {
        return admin.changerStatut(currentUser.utilisateurRequis(), id, StatutUtilisateur.SUSPENDU);
    }

    @MutationMapping
    public Utilisateur reactiverUtilisateur(@Argument Long id) {
        return admin.changerStatut(currentUser.utilisateurRequis(), id, StatutUtilisateur.ACTIF);
    }

    @MutationMapping
    public Utilisateur changerRole(@Argument Long id, @Argument Role role) {
        return admin.changerRole(currentUser.utilisateurRequis(), id, role);
    }

    @MutationMapping
    public boolean supprimerEvenementModeration(@Argument Long id) {
        return admin.supprimerEvenement(id);
    }

    @MutationMapping
    public Categorie creerCategorie(@Argument String nom, @Argument String description) {
        return admin.creerCategorie(nom, description);
    }

    @MutationMapping
    public boolean supprimerCategorie(@Argument Long id) {
        return admin.supprimerCategorie(id);
    }
}
