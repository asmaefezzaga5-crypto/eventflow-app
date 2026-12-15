package com.eventflow.dto;

import com.eventflow.domain.Billet;
import com.eventflow.domain.ResultatScan;

public record ResultatValidation(boolean accepte, ResultatScan resultat, String motif,
                                 String participantNom, Billet billet) {
}
