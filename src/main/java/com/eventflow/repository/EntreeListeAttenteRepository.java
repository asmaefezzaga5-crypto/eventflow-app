package com.eventflow.repository;

import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Utilisateur;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

public interface EntreeListeAttenteRepository extends JpaRepository<EntreeListeAttente, Long> {

    Optional<EntreeListeAttente> findFirstByEvenementOrderByIdAsc(Evenement evenement);

    Optional<EntreeListeAttente> findByParticipantAndEvenement(Utilisateur participant, Evenement evenement);

    boolean existsByParticipantAndEvenement(Utilisateur participant, Evenement evenement);

    List<EntreeListeAttente> findByEvenement(Evenement evenement);

    List<EntreeListeAttente> findByParticipantOrderByDateInscriptionDesc(Utilisateur participant);

    long countByEvenement(Evenement evenement);

    long countByEvenementAndIdLessThan(Evenement evenement, Long id);
}
