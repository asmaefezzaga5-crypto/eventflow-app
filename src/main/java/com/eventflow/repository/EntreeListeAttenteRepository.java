package com.eventflow.repository;

import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.StatutAttente;
import com.eventflow.domain.Utilisateur;
import java.time.LocalDateTime;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface EntreeListeAttenteRepository extends JpaRepository<EntreeListeAttente, Long> {

    Optional<EntreeListeAttente> findFirstByEvenementOrderByIdAsc(Evenement evenement);

    Optional<EntreeListeAttente> findByParticipantAndEvenement(Utilisateur participant, Evenement evenement);

    boolean existsByParticipantAndEvenement(Utilisateur participant, Evenement evenement);

    List<EntreeListeAttente> findByEvenement(Evenement evenement);

    List<EntreeListeAttente> findByParticipantOrderByDateInscriptionDesc(Utilisateur participant);

    long countByEvenement(Evenement evenement);

    long countByEvenementAndIdLessThan(Evenement evenement, Long id);

    // ---- Historique et statuts (les demandes ne sont jamais supprimees) ----

    Optional<EntreeListeAttente> findFirstByEvenementAndStatutOrderByIdAsc(Evenement evenement, StatutAttente statut);

    /** Demande ouverte (EN_ATTENTE ou PROPOSEE) d'un participant pour un evenement. */
    Optional<EntreeListeAttente> findFirstByParticipantAndEvenementAndStatutInOrderByIdDesc(
            Utilisateur participant, Evenement evenement, Collection<StatutAttente> statuts);

    boolean existsByParticipantAndEvenementAndStatutIn(Utilisateur participant, Evenement evenement,
                                                       Collection<StatutAttente> statuts);

    long countByEvenementAndStatut(Evenement evenement, StatutAttente statut);

    long countByEvenementAndStatutIn(Evenement evenement, Collection<StatutAttente> statuts);

    /** Rang dans la file : nombre de demandes EN_ATTENTE inscrites avant celle-ci. */
    long countByEvenementAndStatutAndIdLessThan(Evenement evenement, StatutAttente statut, Long id);

    List<EntreeListeAttente> findByEvenementOrderByIdAsc(Evenement evenement);

    List<EntreeListeAttente> findByEvenementAndStatutOrderByIdAsc(Evenement evenement, StatutAttente statut);

    List<EntreeListeAttente> findByEvenementAndStatutAndDateLimiteConfirmationBefore(
            Evenement evenement, StatutAttente statut, LocalDateTime limite);

    /** Evenements ayant au moins une proposition dont l'echeance est passee (traitement par l'expiration). */
    @Query("select distinct e.evenement.id from EntreeListeAttente e "
            + "where e.statut = :statut and e.dateLimiteConfirmation < :maintenant")
    List<Long> evenementIdsAvecPropositionsExpirees(@Param("statut") StatutAttente statut,
                                                    @Param("maintenant") LocalDateTime maintenant);

    /** Total des places demandees par les demandes d'un statut donne. */
    @Query("select coalesce(sum(e.nombrePlaces), 0) from EntreeListeAttente e "
            + "where e.evenement = :evenement and e.statut = :statut")
    long sommePlaces(@Param("evenement") Evenement evenement, @Param("statut") StatutAttente statut);
}
