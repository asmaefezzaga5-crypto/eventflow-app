package com.eventflow.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Delivre automatiquement les certificats apres la fin des evenements. Chaque evenement est traite dans sa propre
 * transaction (appel via le proxy du service). Seuls les evenements termines recemment sont consideres, pour ne pas
 * notifier en masse les participants d'evenements anciens.
 */
@Component
public class GenerationCertificatsTask {

    private static final Logger LOG = LoggerFactory.getLogger(GenerationCertificatsTask.class);

    private final CertificatService certificats;
    private final boolean actif;
    private final int fenetreJours;

    public GenerationCertificatsTask(CertificatService certificats,
                                     @Value("${eventflow.certificats.generation-automatique:true}") boolean actif,
                                     @Value("${eventflow.certificats.fenetre-generation-jours:30}") int fenetreJours) {
        this.certificats = certificats;
        this.actif = actif;
        this.fenetreJours = fenetreJours;
    }

    @Scheduled(cron = "${eventflow.certificats.cron-generation:0 */15 * * * *}")
    public void generer() {
        if (!actif) {
            return;
        }
        for (Long evenementId : certificats.evenementsAGenerer(fenetreJours)) {
            try {
                int crees = certificats.genererAutomatiquement(evenementId);
                if (crees > 0) {
                    LOG.info("Certificats : {} certificat(s) delivre(s) pour l'evenement {}", crees, evenementId);
                }
            } catch (RuntimeException e) {
                LOG.warn("Certificats : generation impossible pour l'evenement {}", evenementId, e);
            }
        }
    }
}
