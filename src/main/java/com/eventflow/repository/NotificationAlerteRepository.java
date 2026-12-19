package com.eventflow.repository;

import com.eventflow.domain.Notification;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import org.springframework.data.jpa.repository.JpaRepository;

/** Sert a ne jamais envoyer deux fois la meme alerte a la meme personne. */
public interface NotificationAlerteRepository extends JpaRepository<Notification, Long> {

    boolean existsByUtilisateurAndTypeAndTitre(Utilisateur utilisateur, TypeNotification type, String titre);
}
