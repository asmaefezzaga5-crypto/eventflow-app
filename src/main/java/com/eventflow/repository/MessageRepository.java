package com.eventflow.repository;

import com.eventflow.domain.Connexion;
import com.eventflow.domain.Message;
import com.eventflow.domain.Utilisateur;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface MessageRepository extends JpaRepository<Message, Long> {

    List<Message> findByConnexionOrderByDateEnvoiAscIdAsc(Connexion connexion);

    Optional<Message> findFirstByConnexionOrderByDateEnvoiDescIdDesc(Connexion connexion);

    long countByConnexionAndExpediteurNotAndLuFalse(Connexion connexion, Utilisateur utilisateur);

    @Modifying
    @Query("update Message m set m.lu = true where m.connexion = :c and m.expediteur <> :moi and m.lu = false")
    int marquerLus(@Param("c") Connexion connexion, @Param("moi") Utilisateur moi);
}
