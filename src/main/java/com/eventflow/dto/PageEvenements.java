package com.eventflow.dto;

import com.eventflow.domain.Evenement;
import java.util.List;

public record PageEvenements(List<Evenement> contenu, int page, int totalElements, int totalPages) {
}
