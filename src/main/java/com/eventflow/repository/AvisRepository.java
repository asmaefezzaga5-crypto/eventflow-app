package com.eventflow.repository;

import com.eventflow.domain.Avis;
import com.eventflow.domain.Utilisateur;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface AvisRepository extends JpaRepository<Avis, Long> {

    List<Avis> findByEvenementIdOrderByDateCreationDesc(Long evenementId);

    Optional<Avis> findByUtilisateurAndEvenementId(Utilisateur utilisateur, Long evenementId);

    long countByEvenementId(Long evenementId);

    @Query("select avg(a.note) from Avis a where a.evenement.id = :id")
    Double moyenne(@Param("id") Long evenementId);
}
