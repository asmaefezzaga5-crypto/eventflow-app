package com.eventflow.dto;

import java.util.List;

/** Etat de la liste d'attente d'un evenement : places libres, places retenues pour une proposition, demandes. */
public record SituationAttente(int placesDisponibles, int placesRetenues, int nbEnAttente, int nbPropositions,
                               int delaiConfirmationMinutes, List<DemandeAttente> demandes) {
}
