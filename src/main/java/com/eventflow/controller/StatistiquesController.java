package com.eventflow.controller;

import com.eventflow.dto.ParticipantEvenement;
import com.eventflow.dto.StatistiquesEvenement;
import com.eventflow.dto.TableauDeBord;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.StatistiquesService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class StatistiquesController {

    private final StatistiquesService statistiquesService;
    private final CurrentUserService currentUser;

    public StatistiquesController(StatistiquesService statistiquesService, CurrentUserService currentUser) {
        this.statistiquesService = statistiquesService;
        this.currentUser = currentUser;
    }

    @QueryMapping
    @PreAuthorize("hasAnyRole('ORGANISATEUR', 'ADMINISTRATEUR')")
    public StatistiquesEvenement statistiquesEvenement(@Argument Long evenementId) {
        return statistiquesService.statistiques(evenementId, currentUser.utilisateurRequis());
    }

    @QueryMapping
    @PreAuthorize("hasAnyRole('ORGANISATEUR', 'ADMINISTRATEUR')")
    public List<ParticipantEvenement> participantsEvenement(@Argument Long evenementId) {
        return statistiquesService.participants(evenementId, currentUser.utilisateurRequis());
    }

    @QueryMapping
    @PreAuthorize("hasRole('ORGANISATEUR')")
    public TableauDeBord tableauDeBord() {
        return statistiquesService.tableauDeBord(currentUser.utilisateurRequis());
    }
}
