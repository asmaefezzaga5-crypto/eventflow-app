
package com.eventflow.repository;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Certificat;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import jakarta.persistence.LockModeType;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface BilletRepository extends JpaRepository<Billet, Long> {

    List<Billet> findByReservation(Reservation reservation);

    @Query("select count(b) from Billet b where b.reservation.evenement = :evenement and b.statut = :statut")
    long compter(@Param("evenement") Evenement evenement,
                 @Param("statut") StatutBillet statut);

    /** Participants ayant un billet dans un statut donne. */
    @Query("select distinct b.reservation.participant from Billet b "
            + "where b.reservation.evenement = :evenement and b.statut = :statut")
    List<Utilisateur> participantsAvecStatut(
            @Param("evenement") Evenement evenement,
            @Param("statut") StatutBillet statut);

    @Query("select b from Billet b where b.reservation.participant = :participant "
            + "order by b.dateEmission desc, b.id desc")
    List<Billet> findDuParticipant(
            @Param("participant") Utilisateur participant);

    /** Verrou en ecriture pour eviter deux validations simultanees. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select b from Billet b where b.codeQR = :code")
    Optional<Billet> findByCodeQRForUpdate(@Param("code") String code);

    /** Billets d'un evenement dans un statut donne. */
    @Query("select b from Billet b where b.reservation.evenement = :evenement "
            + "and b.statut = :statut "
            + "order by b.dateValidation asc, b.id asc")
    List<Billet> findParEvenementEtStatut(
            @Param("evenement") Evenement evenement,
            @Param("statut") StatutBillet statut);

    /** Historique des validations les plus recentes. */
    @Query("select b from Billet b where b.reservation.evenement = :evenement "
            + "and b.statut = :statut "
            + "order by b.dateValidation desc, b.id desc")
    List<Billet> recentsParEvenementEtStatut(
            @Param("evenement") Evenement evenement,
            @Param("statut") StatutBillet statut,
            Pageable pageable);

    /** Participants presents avec une reservation confirmee. */
    @Query("select distinct r.participant from Billet b "
            + "join b.reservation r "
            + "where r.evenement = :evenement "
            + "and b.statut = :statutBillet "
            + "and r.statut = :statutReservation")
    List<Utilisateur> participantsAvecBilletEtReservation(
            @Param("evenement") Evenement evenement,
            @Param("statutBillet") StatutBillet statutBillet,
            @Param("statutReservation") StatutReservation statutReservation);

    /** Evenements termines ayant au moins un participant eligible sans certificat. */
    @Query("select distinct e.id from Billet b "
            + "join b.reservation r "
            + "join r.evenement e "
            + "where b.statut = :statutBillet "
            + "and r.statut = :statutReservation "
            + "and e.dateFin <= :maintenant "
            + "and e.dateFin >= :dateLimite "
            + "and not exists ("
            + "select c.id from Certificat c "
            + "where c.evenement = e "
            + "and c.participant = r.participant"
            + ")")
    List<Long> evenementsTerminesAvecCertificatsManquants(
            @Param("statutBillet") StatutBillet statutBillet,
            @Param("statutReservation") StatutReservation statutReservation,
            @Param("maintenant") LocalDateTime maintenant,
            @Param("dateLimite") LocalDateTime dateLimite);

    List<Billet> findByReservationEvenement(Evenement evenement);

    List<Billet> findByStatutAndDateValidationGreaterThanEqualAndDateValidationLessThan(
            StatutBillet statut, LocalDateTime debut, LocalDateTime fin);
}
