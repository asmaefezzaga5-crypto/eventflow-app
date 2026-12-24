package com.eventflow.dto;

import java.util.List;

public record EligibiliteCertificats(boolean evenementTermine, int nbEligibles, int nbCertificats, int nbRestants,
                                     List<ParticipantEligible> participants) {
}
