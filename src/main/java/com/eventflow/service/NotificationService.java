package com.eventflow.service;

import com.eventflow.domain.Notification;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.event.PushDemandeEvent;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.NotificationRepository;
import com.eventflow.repository.UtilisateurRepository;
import java.util.List;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Boite de reception des notifications (BF-23) et declenchement des notifications push. */
@Service
public class NotificationService {

    private final NotificationRepository notifications;
    private final UtilisateurRepository utilisateurs;
    private final ApplicationEventPublisher publisher;

    public NotificationService(NotificationRepository notifications, UtilisateurRepository utilisateurs,
                               ApplicationEventPublisher publisher) {
        this.notifications = notifications;
        this.utilisateurs = utilisateurs;
        this.publisher = publisher;
    }

    /** Enregistre la notification dans la transaction en cours ; le push part apres la validation. */
    @Transactional
    public Notification notifier(Utilisateur destinataire, TypeNotification type, String titre, String contenu) {
        Notification n = new Notification();
        n.setUtilisateur(destinataire);
        n.setType(type);
        n.setTitre(titre);
        n.setContenu(contenu);
        n = notifications.save(n);
        String jeton = destinataire.getJetonFcm();
        if (jeton != null && !jeton.isBlank()) {
            publisher.publishEvent(new PushDemandeEvent(jeton, titre, contenu));
        }
        return n;
    }

    @Transactional(readOnly = true)
    public List<Notification> mesNotifications(Utilisateur utilisateur, boolean nonLuesSeulement) {
        return nonLuesSeulement
                ? notifications.findByUtilisateurAndLueFalseOrderByDateEnvoiDescIdDesc(utilisateur)
                : notifications.findByUtilisateurOrderByDateEnvoiDescIdDesc(utilisateur);
    }

    @Transactional(readOnly = true)
    public int nombreNonLues(Utilisateur utilisateur) {
        return (int) notifications.countByUtilisateurAndLueFalse(utilisateur);
    }

    @Transactional
    public Notification marquerLue(Long id, Utilisateur utilisateur) {
        Notification n = notifications.findById(id)
                .orElseThrow(() -> ApiException.introuvable("Notification introuvable"));
        if (!n.getUtilisateur().getId().equals(utilisateur.getId())) {
            throw ApiException.interdit("Cette notification ne vous appartient pas");
        }
        n.setLue(true);
        return notifications.save(n);
    }

    @Transactional
    public int marquerToutesLues(Utilisateur utilisateur) {
        return notifications.marquerToutesLues(utilisateur);
    }

    @Transactional
    public boolean enregistrerJeton(Utilisateur utilisateur, String jeton) {
        if (jeton == null || jeton.isBlank()) {
            throw ApiException.demandeInvalide("Le jeton FCM est obligatoire");
        }
        utilisateur.setJetonFcm(jeton.trim());
        utilisateurs.save(utilisateur);
        return true;
    }
}
