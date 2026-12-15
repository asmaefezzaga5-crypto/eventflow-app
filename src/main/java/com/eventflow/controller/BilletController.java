package com.eventflow.controller;

import com.eventflow.dto.ResultatValidation;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.BilletService;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class BilletController {

    private final BilletService billetService;
    private final CurrentUserService currentUser;

    public BilletController(BilletService billetService, CurrentUserService currentUser) {
        this.billetService = billetService;
        this.currentUser = currentUser;
    }

    @MutationMapping
    @PreAuthorize("hasAnyRole('ORGANISATEUR', 'ADMINISTRATEUR')")
    public ResultatValidation validerBillet(@Argument String codeQR, @Argument Long evenementId) {
        return billetService.valider(codeQR, evenementId, currentUser.utilisateurRequis());
    }
}
