package com.eventflow.controller;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.ReservationService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.graphql.data.method.annotation.SchemaMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class ReservationController {

    private final ReservationService reservationService;
    private final CurrentUserService currentUser;

    public ReservationController(ReservationService reservationService, CurrentUserService currentUser) {
        this.reservationService = reservationService;
        this.currentUser = currentUser;
    }

    @MutationMapping
    @PreAuthorize("hasRole('PARTICIPANT')")
    public Reservation reserver(@Argument Long evenementId, @Argument int nombrePlaces) {
        return reservationService.reserver(evenementId, nombrePlaces, currentUser.utilisateurRequis());
    }

    @MutationMapping
    @PreAuthorize("hasRole('PARTICIPANT')")
    public Reservation annulerReservation(@Argument Long id) {
        return reservationService.annuler(id, currentUser.utilisateurRequis());
    }

    @QueryMapping
    @PreAuthorize("hasRole('PARTICIPANT')")
    public List<Reservation> mesReservations() {
        return reservationService.mesReservations(currentUser.utilisateurRequis());
    }

    @QueryMapping
    @PreAuthorize("hasRole('PARTICIPANT')")
    public List<Billet> mesBillets() {
        return reservationService.mesBillets(currentUser.utilisateurRequis());
    }

    @SchemaMapping(typeName = "Reservation", field = "billets")
    public List<Billet> billets(Reservation reservation) {
        return reservationService.billetsDe(reservation);
    }

    @SchemaMapping(typeName = "Billet", field = "evenement")
    public Evenement evenement(Billet billet) {
        return billet.getReservation().getEvenement();
    }
}
