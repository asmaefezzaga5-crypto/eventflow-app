package com.eventflow.repository;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.Utilisateur;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;

public interface EvenementRepository extends JpaRepository<Evenement, Long>, JpaSpecificationExecutor<Evenement> {

    List<Evenement> findByOrganisateurOrderByDateDebutAsc(Utilisateur organisateur);
}
