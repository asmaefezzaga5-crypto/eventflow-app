package com.eventflow.controller;

import com.eventflow.domain.Evenement;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.RecommandationService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class RecommandationController {

    private final RecommandationService recommandationService;
    private final CurrentUserService currentUser;

    public RecommandationController(RecommandationService recommandationService, CurrentUserService currentUser) {
        this.recommandationService = recommandationService;
        this.currentUser = currentUser;
    }

    @QueryMapping
    @PreAuthorize("isAuthenticated()")
    public List<Evenement> recommandations(@Argument Integer limite) {
        return recommandationService.recommander(currentUser.utilisateurRequis(), limite == null ? 10 : limite);
    }
}
