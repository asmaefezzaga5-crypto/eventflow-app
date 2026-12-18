package com.eventflow.controller;

import com.eventflow.domain.Avis;
import com.eventflow.domain.Evenement;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.AvisService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.SchemaMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class AvisController {

    private final AvisService avisService;
    private final CurrentUserService currentUser;

    public AvisController(AvisService avisService, CurrentUserService currentUser) {
        this.avisService = avisService;
        this.currentUser = currentUser;
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public Avis laisserAvis(@Argument Long evenementId, @Argument int note, @Argument String commentaire) {
        return avisService.laisser(currentUser.utilisateurRequis(), evenementId, note, commentaire);
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public boolean supprimerAvis(@Argument Long evenementId) {
        return avisService.supprimer(currentUser.utilisateurRequis(), evenementId);
    }

    @SchemaMapping(typeName = "Evenement", field = "avis")
    public List<Avis> avis(Evenement evenement) {
        return avisService.lister(evenement.getId());
    }

    @SchemaMapping(typeName = "Evenement", field = "noteMoyenne")
    public Double noteMoyenne(Evenement evenement) {
        return avisService.moyenne(evenement.getId());
    }

    @SchemaMapping(typeName = "Evenement", field = "nbAvis")
    public int nbAvis(Evenement evenement) {
        return avisService.nombre(evenement.getId());
    }

    @SchemaMapping(typeName = "Avis", field = "auteurNom")
    public String auteurNom(Avis avis) {
        return avis.getUtilisateur().getNom();
    }

    @SchemaMapping(typeName = "Avis", field = "dateCreation")
    public String dateCreation(Avis avis) {
        return avis.getDateCreation().toString();
    }
}
