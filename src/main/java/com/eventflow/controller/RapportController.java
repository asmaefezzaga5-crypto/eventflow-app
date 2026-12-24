package com.eventflow.controller;

import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.RapportService;
import com.eventflow.service.StatistiquesService;
import java.util.Optional;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.graphql.execution.ErrorType;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.ResponseBody;

/** Rapport PDF d'un evenement (BF-31) : URL fournie par GraphQL, telechargement par REST avec le jeton. */
@Controller
public class RapportController {

    private final RapportService rapportService;
    private final StatistiquesService statistiquesService;
    private final CurrentUserService currentUser;

    public RapportController(RapportService rapportService, StatistiquesService statistiquesService,
                             CurrentUserService currentUser) {
        this.rapportService = rapportService;
        this.statistiquesService = statistiquesService;
        this.currentUser = currentUser;
    }

    @QueryMapping
    @PreAuthorize("hasAnyRole('ORGANISATEUR', 'ADMINISTRATEUR')")
    public String urlRapportEvenement(@Argument Long evenementId) {
        // leve une erreur si l'utilisateur n'est ni l'organisateur ni administrateur
        statistiquesService.statistiques(evenementId, currentUser.utilisateurRequis());
        return "/api/evenements/" + evenementId + "/rapport.pdf";
    }

    @GetMapping("/api/evenements/{id}/rapport.pdf")
    @ResponseBody
    public ResponseEntity<byte[]> telecharger(@PathVariable Long id) {
        Optional<Utilisateur> utilisateur = currentUser.utilisateurCourant();
        if (utilisateur.isEmpty()) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        try {
            byte[] pdf = rapportService.pdf(id, utilisateur.get());
            return ResponseEntity.ok()
                    .contentType(MediaType.APPLICATION_PDF)
                    .header(HttpHeaders.CONTENT_DISPOSITION, "inline; filename=rapport-evenement-" + id + ".pdf")
                    .body(pdf);
        } catch (ApiException e) {
            HttpStatus statut = HttpStatus.BAD_REQUEST;
            if (e.getType() == ErrorType.FORBIDDEN) {
                statut = HttpStatus.FORBIDDEN;
            } else if (e.getType() == ErrorType.NOT_FOUND) {
                statut = HttpStatus.NOT_FOUND;
            }
            return ResponseEntity.status(statut).build();
        }
    }
}
