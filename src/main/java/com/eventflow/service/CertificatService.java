package com.eventflow.service;

import com.eventflow.domain.Certificat;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.VerificationCertificat;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.CertificatRepository;
import com.eventflow.repository.EvenementRepository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Certificats de participation pour les participants presents (BF-25, BF-32). */
@Service
public class CertificatService {

    private final CertificatRepository certificats;
    private final EvenementRepository evenements;
    private final BilletRepository billets;
    private final NotificationService notifications;
    private final CertificatPdfService pdfService;
    private final boolean evenementCommenceRequis;

    public CertificatService(CertificatRepository certificats, EvenementRepository evenements,
                             BilletRepository billets, NotificationService notifications,
                             CertificatPdfService pdfService,
                             @Value("${eventflow.certificats.evenement-commence-requis}") boolean evenementCommenceRequis) {
        this.certificats = certificats;
        this.evenements = evenements;
        this.billets = billets;
        this.notifications = notifications;
        this.pdfService = pdfService;
        this.evenementCommenceRequis = evenementCommenceRequis;
    }

    /** Genere un certificat pour chaque participant present (billet utilise), sans doublon. */
    @Transactional
    public List<Certificat> genererPourEvenement(Long evenementId, Utilisateur demandeur) {
        Evenement evenement = evenements.findById(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        boolean proprietaire = evenement.getOrganisateur().getId().equals(demandeur.getId());
        if (!proprietaire && demandeur.getRole() != Role.ADMINISTRATEUR) {
            throw ApiException.interdit("Seul l'organisateur de l'evenement peut generer les certificats");
        }
        if (evenementCommenceRequis && evenement.getDateDebut().isAfter(LocalDateTime.now())) {
            throw ApiException.demandeInvalide(
                    "Les certificats ne peuvent etre generes qu'apres le debut de l'evenement");
        }

        for (Utilisateur present : billets.participantsAvecStatut(evenement, StatutBillet.UTILISE)) {
            if (certificats.findByParticipantAndEvenement(present, evenement).isPresent()) {
                continue;
            }
            Certificat certificat = new Certificat();
            certificat.setParticipant(present);
            certificat.setEvenement(evenement);
            certificat.setNumero(nouveauNumero(evenement, present));
            certificats.save(certificat);
            notifications.notifier(present, TypeNotification.CONFIRMATION, "Certificat disponible",
                    "Votre certificat de participation a « " + evenement.getTitre() + " » est disponible.");
        }
        return certificats.findByEvenementOrderByIdAsc(evenement);
    }

    @Transactional(readOnly = true)
    public List<Certificat> mesCertificats(Utilisateur participant) {
        return certificats.findByParticipantOrderByDateGenerationDesc(participant);
    }

    /** Verification publique de l'authenticite d'un certificat a partir de son numero. */
    @Transactional(readOnly = true)
    public VerificationCertificat verifier(String numero) {
        Optional<Certificat> trouve = numero == null ? Optional.empty() : certificats.findByNumero(numero.trim());
        if (trouve.isEmpty()) {
            return new VerificationCertificat(false, numero, null, null, null);
        }
        Certificat c = trouve.get();
        return new VerificationCertificat(true, c.getNumero(), c.getParticipant().getNom(),
                c.getEvenement().getTitre(), c.getDateGeneration().toString());
    }

    @Transactional(readOnly = true)
    public byte[] pdf(String numero, Utilisateur demandeur) {
        Certificat certificat = certificats.findByNumero(numero)
                .orElseThrow(() -> ApiException.introuvable("Certificat introuvable"));
        boolean titulaire = certificat.getParticipant().getId().equals(demandeur.getId());
        boolean organisateur = certificat.getEvenement().getOrganisateur().getId().equals(demandeur.getId());
        if (!titulaire && !organisateur && demandeur.getRole() != Role.ADMINISTRATEUR) {
            throw ApiException.interdit("Ce certificat ne vous est pas accessible");
        }
        return pdfService.generer(certificat);
    }

    private String nouveauNumero(Evenement evenement, Utilisateur participant) {
        String hasard = UUID.randomUUID().toString().substring(0, 8).toUpperCase();
        return "EF-" + evenement.getId() + "-" + participant.getId() + "-" + hasard;
    }
}
