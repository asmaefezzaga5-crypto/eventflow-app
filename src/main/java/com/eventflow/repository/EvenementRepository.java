package com.eventflow.repository;

import java.time.LocalDateTime;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.Utilisateur;
import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface EvenementRepository extends JpaRepository<Evenement, Long>, JpaSpecificationExecutor<Evenement> {

    List<Evenement> findByOrganisateurOrderByDateDebutAsc(Utilisateur organisateur);

    List<Evenement> findByStatutOrderByDateCreationAsc(StatutEvenement statut);

    /** Charge l'evenement avec un verrou en ecriture : la verification de capacite devient atomique (BNF-10). */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select e from Evenement e where e.id = :id")
    Optional<Evenement> findByIdForUpdate(@Param("id") Long id);

    List<Evenement> findByDateDebutGreaterThanEqualAndDateDebutLessThan(LocalDateTime debut, LocalDateTime fin);
}
