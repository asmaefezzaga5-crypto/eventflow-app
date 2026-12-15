package com.eventflow.repository;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import java.time.LocalDateTime;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface ReservationRepository extends JpaRepository<Reservation, Long> {

    List<Reservation> findByParticipantOrderByDateReservationDesc(Utilisateur participant);

    boolean existsByEvenement(Evenement evenement);

    List<Reservation> findByEvenementAndStatutOrderByDateReservationAsc(Evenement evenement, StatutReservation statut);

    /** Reservations confirmees dont l'evenement commence dans la fenetre donnee et sans rappel deja envoye. */
    @Query("select r from Reservation r where r.statut = :statut and r.rappelEnvoye = false "
            + "and r.evenement.dateDebut > :debut and r.evenement.dateDebut <= :fin")
    List<Reservation> aRappeler(@Param("statut") StatutReservation statut,
                                @Param("debut") LocalDateTime debut,
                                @Param("fin") LocalDateTime fin);
}
