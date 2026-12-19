package com.eventflow.controller;

import com.eventflow.service.AlerteMeteoService;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class AlerteMeteoController {

    private final AlerteMeteoService alertes;

    public AlerteMeteoController(AlerteMeteoService alertes) {
        this.alertes = alertes;
    }

    @MutationMapping
    @PreAuthorize("hasRole('ADMINISTRATEUR')")
    public int declencherAlertesMeteo(@Argument Boolean simuler) {
        return alertes.envoyerAlertes(Boolean.TRUE.equals(simuler));
    }
}
