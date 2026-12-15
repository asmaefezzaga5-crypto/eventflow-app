package com.eventflow.service;

import com.eventflow.event.PushDemandeEvent;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/** Envoie les notifications push une fois la transaction validee ; un echec d'envoi n'annule rien. */
@Component
public class PushListener {

    private static final Logger LOG = LoggerFactory.getLogger(PushListener.class);

    private final PushSender pushSender;

    public PushListener(PushSender pushSender) {
        this.pushSender = pushSender;
    }

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void surDemande(PushDemandeEvent evenement) {
        try {
            pushSender.envoyer(evenement.jeton(), evenement.titre(), evenement.contenu());
        } catch (RuntimeException e) {
            LOG.warn("Notification push non envoyee : {}", e.getMessage());
        }
    }
}
