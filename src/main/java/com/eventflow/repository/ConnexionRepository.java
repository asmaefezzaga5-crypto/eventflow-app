package com.eventflow.repository;

import com.eventflow.domain.Connexion;
import com.eventflow.domain.StatutConnexion;
import com.eventflow.domain.Utilisateur;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface ConnexionRepository extends JpaRepository<Connexion, Long> {

    /** Relation entre deux utilisateurs, quel que soit le sens de la demande. */
    @Query("select c from Connexion c where (c.demandeur = :a and c.destinataire = :b) "
            + "or (c.demandeur = :b and c.destinataire = :a)")
    List<Connexion> entre(@Param("a") Utilisateur a, @Param("b") Utilisateur b);

    @Query("select c from Connexion c where c.statut = com.eventflow.domain.StatutConnexion.ACCEPTEE "
            + "and (c.demandeur = :u or c.destinataire = :u) order by c.dateReponse desc, c.id desc")
    List<Connexion> acceptees(@Param("u") Utilisateur utilisateur);

    List<Connexion> findByDestinataireAndStatutOrderByDateCreationDesc(Utilisateur destinataire, StatutConnexion statut);

    long countByStatut(StatutConnexion statut);
}
