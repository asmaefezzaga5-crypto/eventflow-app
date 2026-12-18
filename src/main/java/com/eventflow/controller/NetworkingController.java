package com.eventflow.controller;

import com.eventflow.domain.Connexion;
import com.eventflow.domain.Message;
import com.eventflow.dto.ProfilPublic;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.NetworkingService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.graphql.data.method.annotation.SchemaMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class NetworkingController {

    private final NetworkingService networking;
    private final CurrentUserService currentUser;

    public NetworkingController(NetworkingService networking, CurrentUserService currentUser) {
        this.networking = networking;
        this.currentUser = currentUser;
    }

    @QueryMapping
    @PreAuthorize("isAuthenticated()")
    public ProfilPublic profilPublic(@Argument Long id) {
        return networking.profilPublic(currentUser.utilisateurRequis(), id);
    }

    @QueryMapping
    @PreAuthorize("isAuthenticated()")
    public List<ProfilPublic> participants(@Argument Long evenementId) {
        return networking.participants(currentUser.utilisateurRequis(), evenementId);
    }

    @QueryMapping
    @PreAuthorize("isAuthenticated()")
    public List<Connexion> mesConnexions() {
        return networking.mesConnexions(currentUser.utilisateurRequis());
    }

    @QueryMapping
    @PreAuthorize("isAuthenticated()")
    public List<Connexion> demandesRecues() {
        return networking.demandesRecues(currentUser.utilisateurRequis());
    }

    @QueryMapping
    @PreAuthorize("isAuthenticated()")
    public List<Message> messages(@Argument Long connexionId) {
        return networking.messages(currentUser.utilisateurRequis(), connexionId);
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public Connexion envoyerDemandeConnexion(@Argument Long destinataireId) {
        return networking.envoyerDemande(currentUser.utilisateurRequis(), destinataireId);
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public Connexion accepterConnexion(@Argument Long id) {
        return networking.repondre(currentUser.utilisateurRequis(), id, true);
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public Connexion refuserConnexion(@Argument Long id) {
        return networking.repondre(currentUser.utilisateurRequis(), id, false);
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public Message envoyerMessage(@Argument Long connexionId, @Argument String contenu) {
        return networking.envoyerMessage(currentUser.utilisateurRequis(), connexionId, contenu);
    }

    // ---- champs calcules (dependent de l'utilisateur connecte)

    @SchemaMapping(typeName = "Connexion", field = "personne")
    public ProfilPublic personne(Connexion connexion) {
        return networking.personne(connexion, currentUser.utilisateurRequis());
    }

    @SchemaMapping(typeName = "Connexion", field = "dernierMessage")
    public Message dernierMessage(Connexion connexion) {
        return networking.dernierMessage(connexion);
    }

    @SchemaMapping(typeName = "Connexion", field = "nbNonLus")
    public int nbNonLus(Connexion connexion) {
        return networking.nbNonLus(connexion, currentUser.utilisateurRequis());
    }

    @SchemaMapping(typeName = "Connexion", field = "dateCreation")
    public String dateCreationConnexion(Connexion connexion) {
        return connexion.getDateCreation().toString();
    }

    @SchemaMapping(typeName = "Message", field = "moi")
    public boolean moi(Message message) {
        return message.getExpediteur().getId().equals(currentUser.utilisateurRequis().getId());
    }

    @SchemaMapping(typeName = "Message", field = "expediteurNom")
    public String expediteurNom(Message message) {
        return message.getExpediteur().getNom();
    }

    @SchemaMapping(typeName = "Message", field = "dateEnvoi")
    public String dateEnvoi(Message message) {
        return message.getDateEnvoi().toString();
    }
}
