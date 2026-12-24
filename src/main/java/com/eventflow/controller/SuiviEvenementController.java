package com.eventflow.controller;

import com.eventflow.domain.StatutReservation;
import com.eventflow.dto.HistoriqueValidation;
import com.eventflow.dto.PageReservationsEvenement;
import com.eventflow.dto.StatistiquesDetaillees;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.SuiviEvenementService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class SuiviEvenementController {

    private final SuiviEvenementService suivi;
    private final CurrentUserService currentUser;

    public SuiviEvenementController(SuiviEvenementService suivi, CurrentUserService currentUser) {
        this.suivi = suivi;
        this.currentUser = currentUser;
    }

    @QueryMapping
    @PreAuthorize("hasAnyRole('ORGANISATEUR', 'ADMINISTRATEUR')")
    public StatistiquesDetaillees statistiquesDetaillees(@Argument Long evenementId) {
        return suivi.statistiquesDetaillees(evenementId, currentUser.utilisateurRequis());
    }

    @QueryMapping
    @PreAuthorize("hasRole('ORGANISATEUR')")
    public PageReservationsEvenement reservationsEvenement(@Argument Long evenementId, @Argument String recherche,
                                                           @Argument StatutReservation statut,
                                                           @Argument Integer page, @Argument Integer taille) {
        return suivi.reservations(evenementId, recherche, statut, page == null ? 0 : page,
                taille == null ? 20 : taille, currentUser.utilisateurRequis());
    }

    @QueryMapping
    @PreAuthorize("hasRole('ORGANISATEUR')")
    public List<HistoriqueValidation> historiqueValidations(@Argument Long evenementId, @Argument Integer limite) {
        return suivi.historique(evenementId, limite == null ? 50 : limite, currentUser.utilisateurRequis());
    }
}
