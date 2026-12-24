package com.eventflow.controller;

import com.eventflow.domain.Rapport;
import com.eventflow.domain.TypeRapport;
import com.eventflow.exception.ApiException;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.rapport.RapportGestionService;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.graphql.data.method.annotation.SchemaMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
@PreAuthorize("hasAnyRole('ORGANISATEUR', 'ADMINISTRATEUR')")
public class RapportGestionController {

    private final RapportGestionService service;
    private final CurrentUserService currentUser;

    public RapportGestionController(RapportGestionService service, CurrentUserService currentUser) {
        this.service = service;
        this.currentUser = currentUser;
    }

    @MutationMapping
    public Rapport genererRapport(@Argument Long evenementId, @Argument TypeRapport type) {
        return service.generer(evenementId, type, currentUser.utilisateurRequis());
    }

    @MutationMapping
    public Rapport genererRapportGlobal(@Argument String dateDebut, @Argument String dateFin) {
        try {
            return service.genererGlobal(LocalDate.parse(dateDebut), LocalDate.parse(dateFin),
                    currentUser.utilisateurRequis());
        } catch (DateTimeParseException e) {
            throw ApiException.demandeInvalide("Dates attendues au format AAAA-MM-JJ");
        }
    }

    @MutationMapping
    public boolean supprimerRapport(@Argument Long id) {
        service.supprimer(id, currentUser.utilisateurRequis());
        return true;
    }

    @QueryMapping
    public List<Rapport> rapports(@Argument Long evenementId) {
        return service.historique(evenementId, currentUser.utilisateurRequis());
    }

    @QueryMapping
    public Rapport rapport(@Argument Long id) {
        return service.consulter(id, currentUser.utilisateurRequis());
    }

    @SchemaMapping(typeName = "Rapport", field = "auteurNom")
    public String auteurNom(Rapport rapport) {
        return rapport.getAuteur().getNom();
    }

    @SchemaMapping(typeName = "Rapport", field = "urlPdf")
    public String urlPdf(Rapport rapport) {
        return "/api/rapports/" + rapport.getId() + "/pdf";
    }
}
