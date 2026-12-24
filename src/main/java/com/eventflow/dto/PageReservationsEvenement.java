package com.eventflow.dto;

import java.util.List;

public record PageReservationsEvenement(List<ReservationParticipant> contenu, int page, long totalElements,
                                        int totalPages) {
}
