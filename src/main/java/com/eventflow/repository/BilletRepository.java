package com.eventflow.repository;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.Utilisateur;
import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface BilletRepository extends JpaRepository<Billet, Long> {

    List<Billet> findByReservation(Reservation reservation);

    @Query("select count(b) from Billet b where b.reservation.evenement = :evenement and b.statut = :statut")
    long compter(@Param("evenement") Evenement evenement, @Param("statut") StatutBillet statut);

    /** Participants ayant au moins un billet dans le statut donne (par exemple UTILISE = presents). */
    @Query("select distinct b.reservation.participant from Billet b "
            + "where b.reservation.evenement = :evenement and b.statut = :statut")
    List<Utilisateur> participantsAvecStatut(@Param("evenement") Evenement evenement,
                                             @Param("statut") StatutBillet statut);

    @Query("select b from Billet b where b.reservation.participant = :participant order by b.dateEmission desc, b.id desc")
    List<Billet> findDuParticipant(@Param("participant") Utilisateur participant);

    /** Verrou en ecriture : deux scans simultanes du meme billet ne peuvent pas tous les deux le valider. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select b from Billet b where b.codeQR = :code")
    Optional<Billet> findByCodeQRForUpdate(@Param("code") String code);
}
