package com.eventflow.websocket;

import com.eventflow.domain.Connexion;
import com.eventflow.domain.StatutConnexion;
import com.eventflow.domain.StatutUtilisateur;
import com.eventflow.domain.Utilisateur;
import com.eventflow.repository.ConnexionRepository;
import com.eventflow.repository.UtilisateurRepository;
import java.util.Optional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Regle d'acces au flux temps reel : memes conditions que la lecture des messages (BF-22). */
@Service
public class ChatAcces {

    private final UtilisateurRepository utilisateurs;
    private final ConnexionRepository connexions;

    public ChatAcces(UtilisateurRepository utilisateurs, ConnexionRepository connexions) {
        this.utilisateurs = utilisateurs;
        this.connexions = connexions;
    }

    /** Vrai si l'utilisateur actif {@code email} est membre de la connexion acceptee {@code connexionId}. */
    @Transactional(readOnly = true)
    public boolean peutSuivre(String email, Long connexionId) {
        if (email == null || connexionId == null) {
            return false;
        }
        Optional<Utilisateur> u = utilisateurs.findByEmail(email.toLowerCase())
                .filter(x -> x.getStatut() == StatutUtilisateur.ACTIF);
        if (u.isEmpty()) {
            return false;
        }
        Optional<Connexion> c = connexions.findById(connexionId);
        if (c.isEmpty() || c.get().getStatut() != StatutConnexion.ACCEPTEE) {
            return false;
        }
        Long id = u.get().getId();
        return c.get().getDemandeur().getId().equals(id) || c.get().getDestinataire().getId().equals(id);
    }
}
