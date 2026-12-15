package com.eventflow.controller;

import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.CertificatService;
import java.util.Optional;
import org.springframework.graphql.execution.ErrorType;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;

/** Telechargement du PDF d'un certificat (en-tete Authorization: Bearer requis). */
@RestController
public class CertificatRestController {

    private final CertificatService certificatService;
    private final CurrentUserService currentUser;

    public CertificatRestController(CertificatService certificatService, CurrentUserService currentUser) {
        this.certificatService = certificatService;
        this.currentUser = currentUser;
    }

    @GetMapping("/api/certificats/{numero}/pdf")
    public ResponseEntity<byte[]> telecharger(@PathVariable String numero) {
        Optional<Utilisateur> utilisateur = currentUser.utilisateurCourant();
        if (utilisateur.isEmpty()) {
            return ResponseEntity.status(HttpStatus.UNAUTHORIZED).build();
        }
        try {
            byte[] pdf = certificatService.pdf(numero, utilisateur.get());
            return ResponseEntity.ok()
                    .contentType(MediaType.APPLICATION_PDF)
                    .header(HttpHeaders.CONTENT_DISPOSITION, "inline; filename=certificat-" + numero + ".pdf")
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
