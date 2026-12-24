package com.eventflow.controller;

import com.eventflow.domain.PlanSalle;
import com.eventflow.domain.Siege;
import com.eventflow.service.PlanSalleService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.graphql.data.method.annotation.SchemaMapping;
import org.springframework.stereotype.Controller;

@Controller
public class PlanSalleController {

    private final PlanSalleService planSalleService;

    public PlanSalleController(PlanSalleService planSalleService) {
        this.planSalleService = planSalleService;
    }

    /** Plan de salle d'un evenement a places numerotees (null pour les autres evenements). */
    @QueryMapping
    public PlanSalle planSalle(@Argument Long evenementId) {
        return planSalleService.planDe(evenementId).orElse(null);
    }

    @SchemaMapping(typeName = "PlanSalle", field = "sieges")
    public List<Siege> sieges(PlanSalle plan) {
        return planSalleService.sieges(plan);
    }
}
