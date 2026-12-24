package com.eventflow.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Expire les propositions de la liste d'attente dont l'echeance est passee. Chaque evenement est traite dans sa
 * propre transaction (appel via le proxy du service) : un echec sur un evenement n'empeche pas les autres.
 */
@Component
public class ExpirationListeAttenteTask {

    private static final Logger LOG = LoggerFactory.getLogger(ExpirationListeAttenteTask.class);

    private final ListeAttenteService listeAttente;

    public ExpirationListeAttenteTask(ListeAttenteService listeAttente) {
        this.listeAttente = listeAttente;
    }

    @Scheduled(cron = "${eventflow.liste-attente.cron-expiration:0 * * * * *}")
    public void expirer() {
        for (Long evenementId : listeAttente.evenementsAvecPropositionsExpirees()) {
            try {
                int nombre = listeAttente.expirerPourEvenement(evenementId);
                if (nombre > 0) {
                    LOG.info("Liste d'attente : {} proposition(s) expiree(s) pour l'evenement {}", nombre, evenementId);
                }
            } catch (RuntimeException e) {
                LOG.warn("Liste d'attente : expiration impossible pour l'evenement {}", evenementId, e);
            }
        }
    }
}
