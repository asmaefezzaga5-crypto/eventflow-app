package com.eventflow.service;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.ParticipantEvenement;
import com.eventflow.dto.StatistiquesEvenement;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.EvenementRepository;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class RapportService {

    private final StatistiquesService statistiquesService;
    private final EvenementRepository evenements;
    private final RapportPdfService pdfService;

    public RapportService(StatistiquesService statistiquesService, EvenementRepository evenements,
                          RapportPdfService pdfService) {
        this.statistiquesService = statistiquesService;
        this.evenements = evenements;
        this.pdfService = pdfService;
    }

    /** Verifie les droits (organisateur ou administrateur) puis genere le PDF. */
    @Transactional(readOnly = true)
    public byte[] pdf(Long evenementId, Utilisateur demandeur) {
        StatistiquesEvenement stats = statistiquesService.statistiques(evenementId, demandeur);
        List<ParticipantEvenement> participants = statistiquesService.participants(evenementId, demandeur);
        Evenement evenement = evenements.findById(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        return pdfService.generer(evenement, stats, participants);
    }
}
