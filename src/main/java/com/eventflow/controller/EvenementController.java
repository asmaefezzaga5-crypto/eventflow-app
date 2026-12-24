package com.eventflow.controller;

import com.eventflow.domain.Categorie;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.dto.EvenementFiltre;
import com.eventflow.dto.EvenementInput;
import com.eventflow.dto.PageEvenements;
import com.eventflow.repository.CategorieRepository;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.EvenementService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class EvenementController {

    private final EvenementService evenementService;
    private final CategorieRepository categories;
    private final CurrentUserService currentUser;

    public EvenementController(EvenementService evenementService, CategorieRepository categories,
                               CurrentUserService currentUser) {
        this.evenementService = evenementService;
        this.categories = categories;
        this.currentUser = currentUser;
    }

    // ---------- requetes ----------

    @QueryMapping
    public List<Categorie> categories() {
        return categories.findAll();
    }

    @QueryMapping
    public PageEvenements evenements(@Argument EvenementFiltre filtre, @Argument int page, @Argument int taille) {
        return evenementService.rechercher(filtre, page, taille);
    }

    @QueryMapping
    public Evenement evenement(@Argument Long id) {
        return evenementService.consulter(id, currentUser.utilisateurCourant());
    }

    @QueryMapping
    @PreAuthorize("hasRole('ORGANISATEUR')")
    public List<Evenement> mesEvenements() {
        return evenementService.mesEvenements(currentUser.utilisateurRequis());
    }

    @QueryMapping
    @PreAuthorize("hasRole('ADMINISTRATEUR')")
    public List<Evenement> evenementsAModerer() {
        return evenementService.aModerer();
    }

    // ---------- mutations ----------

    @MutationMapping
    @PreAuthorize("hasRole('ORGANISATEUR')")
    public Evenement creerEvenement(@Argument EvenementInput input) {
        return evenementService.creer(input, currentUser.utilisateurRequis());
    }

    @MutationMapping
    @PreAuthorize("hasRole('ORGANISATEUR')")
    public Evenement modifierEvenement(@Argument Long id, @Argument EvenementInput input) {
        return evenementService.modifier(id, input, currentUser.utilisateurRequis());
    }

    @MutationMapping
    @PreAuthorize("hasRole('ORGANISATEUR')")
    public boolean supprimerEvenement(@Argument Long id) {
        return evenementService.supprimer(id, currentUser.utilisateurRequis());
    }

    @MutationMapping
    @PreAuthorize("hasRole('ORGANISATEUR')")
    public Evenement annulerEvenement(@Argument Long id) {
        return evenementService.annuler(id, currentUser.utilisateurRequis());
    }

    @MutationMapping
    @PreAuthorize("hasRole('ADMINISTRATEUR')")
    public Evenement modererEvenement(@Argument Long id, @Argument StatutEvenement statut) {
        return evenementService.moderer(id, statut);
    }
}
