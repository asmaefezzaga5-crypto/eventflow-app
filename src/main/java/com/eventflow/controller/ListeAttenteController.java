package com.eventflow.controller;

import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.ListeAttenteService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.graphql.data.method.annotation.SchemaMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class ListeAttenteController {

    private final ListeAttenteService listeAttenteService;
    private final CurrentUserService currentUser;

    public ListeAttenteController(ListeAttenteService listeAttenteService, CurrentUserService currentUser) {
        this.listeAttenteService = listeAttenteService;
        this.currentUser = currentUser;
    }

    @MutationMapping
    @PreAuthorize("hasRole('PARTICIPANT')")
    public EntreeListeAttente rejoindreListeAttente(@Argument Long evenementId, @Argument int nombrePlaces) {
        return listeAttenteService.rejoindre(evenementId, nombrePlaces, currentUser.utilisateurRequis());
    }

    @MutationMapping
    @PreAuthorize("hasRole('PARTICIPANT')")
    public boolean quitterListeAttente(@Argument Long evenementId) {
        return listeAttenteService.quitter(evenementId, currentUser.utilisateurRequis());
    }

    @QueryMapping
    @PreAuthorize("hasRole('PARTICIPANT')")
    public List<EntreeListeAttente> mesAttentes() {
        return listeAttenteService.mesAttentes(currentUser.utilisateurRequis());
    }

    @SchemaMapping(typeName = "EntreeListeAttente", field = "rang")
    public int rang(EntreeListeAttente entree) {
        return listeAttenteService.rang(entree);
    }
}
