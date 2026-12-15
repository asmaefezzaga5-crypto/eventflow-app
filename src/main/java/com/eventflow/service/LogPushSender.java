package com.eventflow.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** Mode par defaut (developpement) : la notification push est seulement ecrite dans les journaux. */
@Component
@ConditionalOnProperty(name = "eventflow.fcm.enabled", havingValue = "false", matchIfMissing = true)
public class LogPushSender implements PushSender {

    private static final Logger LOG = LoggerFactory.getLogger(LogPushSender.class);

    @Override
    public void envoyer(String jeton, String titre, String contenu) {
        LOG.info("[PUSH simule] {} : {}", titre, contenu);
    }
}
