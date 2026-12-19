package com.eventflow.repository;

import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import java.time.LocalDateTime;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Reservations confirmees des evenements approuves qui commencent bientot (alertes meteo, BF-37). */
public interface ReservationAlerteRepository extends JpaRepository<Reservation, Long> {

    @Query("select r from Reservation r where r.statut = :statut and r.evenement.statut = :statutEvenement "
            + "and r.evenement.dateDebut > :debut and r.evenement.dateDebut <= :fin")
    List<Reservation> aAlerter(@Param("statut") StatutReservation statut,
                               @Param("statutEvenement") StatutEvenement statutEvenement,
                               @Param("debut") LocalDateTime debut,
                               @Param("fin") LocalDateTime fin);
}
