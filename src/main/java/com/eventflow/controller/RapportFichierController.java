package com.eventflow.controller;

import com.eventflow.domain.Rapport;
import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.rapport.RapportGestionService;
import java.util.Optional;
import org.springframework.graphql.execution.ErrorType;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

/** Telechargement d'un rapport enregistre (en-tete Authorization: Bearer requis). */
@RestController
public class RapportFichierController {

    private final RapportGestionService service;
    private final CurrentUserService currentUser;

    public RapportFichierController(RapportGestionService service, CurrentUserService currentUser) {
        this.service = service;
        this.currentUser = currentUser;
    }

    @GetMapping("/api/rapports/{id}/pdf")
    public ResponseEntity<byte[]> telecharger(@PathVariable("id") Long id) {
        Optional<Utilisateur> utilisateur = currentUser.utilisateurCourant();
        if (utilisateur.isEmpty()) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        try {
            Rapport rapport = service.consulter(id, utilisateur.get());
            return ResponseEntity.ok()
                    .contentType(MediaType.APPLICATION_PDF)
                    .header(HttpHeaders.CONTENT_DISPOSITION, "inline; filename=" + rapport.getNomFichier())
                    .body(service.fichier(rapport));
        } catch (ApiException e) {
            HttpStatus statut = e.getType() == ErrorType.FORBIDDEN ? HttpStatus.FORBIDDEN
                    : e.getType() == ErrorType.NOT_FOUND ? HttpStatus.NOT_FOUND : HttpStatus.BAD_REQUEST;
            return ResponseEntity.status(statut).build();
        }
    }
}
