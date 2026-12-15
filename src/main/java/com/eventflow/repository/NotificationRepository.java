package com.eventflow.repository;

import com.eventflow.domain.Notification;
import com.eventflow.domain.Utilisateur;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface NotificationRepository extends JpaRepository<Notification, Long> {

    List<Notification> findByUtilisateurOrderByDateEnvoiDescIdDesc(Utilisateur utilisateur);

    List<Notification> findByUtilisateurAndLueFalseOrderByDateEnvoiDescIdDesc(Utilisateur utilisateur);

    long countByUtilisateurAndLueFalse(Utilisateur utilisateur);

    @Modifying
    @Query("update Notification n set n.lue = true where n.utilisateur = :utilisateur and n.lue = false")
    int marquerToutesLues(@Param("utilisateur") Utilisateur utilisateur);
}
