package com.eventflow.controller;

import com.eventflow.domain.Certificat;
import com.eventflow.dto.EligibiliteCertificats;
import com.eventflow.dto.VerificationCertificat;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.CertificatService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.graphql.data.method.annotation.SchemaMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class CertificatController {

    private final CertificatService certificatService;
    private final CurrentUserService currentUser;

    public CertificatController(CertificatService certificatService, CurrentUserService currentUser) {
        this.certificatService = certificatService;
        this.currentUser = currentUser;
    }

    @MutationMapping
    @PreAuthorize("hasAnyRole('ORGANISATEUR', 'ADMINISTRATEUR')")
    public List<Certificat> genererCertificats(@Argument Long evenementId) {
        return certificatService.genererPourEvenement(evenementId, currentUser.utilisateurRequis());
    }

    @QueryMapping
    @PreAuthorize("hasRole('PARTICIPANT')")
    public List<Certificat> mesCertificats() {
        return certificatService.mesCertificats(currentUser.utilisateurRequis());
    }

    @QueryMapping
    public VerificationCertificat verifierCertificat(@Argument String numero) {
        return certificatService.verifier(numero);
    }

    @SchemaMapping(typeName = "Certificat", field = "urlPdf")
    public String urlPdf(Certificat certificat) {
        return "/api/certificats/" + certificat.getNumero() + "/pdf";
    }

    /** Certificats delivres pour un evenement : proprietaire ou administrateur. */
    @QueryMapping
    @PreAuthorize("hasAnyRole('ORGANISATEUR', 'ADMINISTRATEUR')")
    public List<Certificat> certificatsEvenement(@Argument Long evenementId) {
        return certificatService.certificatsEvenement(evenementId, currentUser.utilisateurRequis());
    }

    /** Participants eligibles (presents, reservation valide) et etat de leurs certificats. */
    @QueryMapping
    @PreAuthorize("hasAnyRole('ORGANISATEUR', 'ADMINISTRATEUR')")
    public EligibiliteCertificats eligibiliteCertificats(@Argument Long evenementId) {
        return certificatService.eligibilite(evenementId, currentUser.utilisateurRequis());
    }
}
