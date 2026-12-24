package com.eventflow.service;

import com.eventflow.domain.Certificat;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.EligibiliteCertificats;
import com.eventflow.dto.ParticipantEligible;
import com.eventflow.dto.VerificationCertificat;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.CertificatRepository;
import com.eventflow.repository.EvenementRepository;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Certificats de participation (BF-25, BF-32).
 *
 * <p>Regles :
 * <ul>
 *   <li>Un certificat n'est delivre qu'APRES la fin effective de l'evenement ({@code dateFin} depassee) et jamais pour
 *       un evenement annule.</li>
 *   <li>Eligible = billet QR effectivement utilise (scanne) ET reservation encore valide (CONFIRMEE). Les absents et
 *       les participants ayant annule n'obtiennent rien.</li>
 *   <li>Un seul certificat par participant et par evenement : la generation prend le verrou de l'evenement, donc deux
 *       generations simultanees (manuelle ou automatique) sont serialisees.</li>
 *   <li>La verification publique ne revele que les initiales du participant.</li>
 * </ul>
 */
@Service
public class CertificatService {

    private final CertificatRepository certificats;
    private final EvenementRepository evenements;
    private final BilletRepository billets;
    private final NotificationService notifications;
    private final CertificatPdfService pdfService;
    private final boolean evenementTermineRequis;

    public CertificatService(CertificatRepository certificats, EvenementRepository evenements,
                             BilletRepository billets, NotificationService notifications,
                             CertificatPdfService pdfService,
                             @Value("${eventflow.certificats.evenement-termine-requis:true}")
                             boolean evenementTermineRequis) {
        this.certificats = certificats;
        this.evenements = evenements;
        this.billets = billets;
        this.notifications = notifications;
        this.pdfService = pdfService;
        this.evenementTermineRequis = evenementTermineRequis;
    }

    /** Genere un certificat pour chaque participant present, sans doublon (declenchement manuel). */
    @Transactional
    public List<Certificat> genererPourEvenement(Long evenementId, Utilisateur demandeur) {
        Evenement evenement = evenements.findByIdForUpdate(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        verifierDroits(evenement, demandeur);
        if (evenement.getStatut() == StatutEvenement.ANNULE) {
            throw ApiException.demandeInvalide("Aucun certificat n'est delivre pour un evenement annule");
        }
        if (evenementTermineRequis && !estTermine(evenement)) {
            throw ApiException.demandeInvalide(
                    "Les certificats ne peuvent etre generes qu'apres la fin de l'evenement");
        }
        creerManquants(evenement);
        return certificats.findByEvenementOrderByIdAsc(evenement);
    }

    /** Generation automatique apres la fin de l'evenement (tache planifiee). Retourne le nombre de certificats crees. */
    @Transactional
    public int genererAutomatiquement(Long evenementId) {
        Optional<Evenement> trouve = evenements.findByIdForUpdate(evenementId);
        if (trouve.isEmpty()) {
            return 0;
        }
        Evenement evenement = trouve.get();
        if (evenement.getStatut() == StatutEvenement.ANNULE || !estTermine(evenement)) {
            return 0;
        }
        return creerManquants(evenement);
    }

    /** Evenements termines depuis moins de {@code fenetreJours} jours ayant des certificats a delivrer. */
    @Transactional(readOnly = true)
    public List<Long> evenementsAGenerer(int fenetreJours) {
        LocalDateTime maintenant = LocalDateTime.now();
        return billets.evenementsTerminesAvecCertificatsManquants(StatutBillet.UTILISE, StatutReservation.CONFIRMEE,
                maintenant, maintenant.minusDays(Math.max(fenetreJours, 1)));
    }

    @Transactional(readOnly = true)
    public List<Certificat> mesCertificats(Utilisateur participant) {
        return certificats.findByParticipantOrderByDateGenerationDesc(participant);
    }

    /** Certificats delivres pour un evenement : proprietaire ou administrateur. */
    @Transactional(readOnly = true)
    public List<Certificat> certificatsEvenement(Long evenementId, Utilisateur demandeur) {
        Evenement evenement = evenements.findById(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        verifierDroits(evenement, demandeur);
        return certificats.findByEvenementOrderByIdAsc(evenement);
    }

    /** Participants eligibles (presents avec reservation valide) et etat de leur certificat. */
    @Transactional(readOnly = true)
    public EligibiliteCertificats eligibilite(Long evenementId, Utilisateur demandeur) {
        Evenement evenement = evenements.findById(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        verifierDroits(evenement, demandeur);

        Map<Long, String> numeros = new HashMap<>();
        for (Certificat c : certificats.findByEvenementOrderByIdAsc(evenement)) {
            numeros.put(c.getParticipant().getId(), c.getNumero());
        }
        List<ParticipantEligible> participants = new ArrayList<>();
        int delivres = 0;
        for (Utilisateur present : billets.participantsAvecBilletEtReservation(
                evenement, StatutBillet.UTILISE, StatutReservation.CONFIRMEE)) {
            String numero = numeros.get(present.getId());
            if (numero != null) {
                delivres++;
            }
            participants.add(new ParticipantEligible(present.getNom(), numero != null, numero));
        }
        boolean termine = evenement.getStatut() != StatutEvenement.ANNULE && estTermine(evenement);
        return new EligibiliteCertificats(termine, participants.size(), delivres, participants.size() - delivres,
                participants);
    }

    /**
     * Verification publique d'authenticite a partir du numero : aucune donnee personnelle complete n'est revelee,
     * seulement les initiales du participant, de quoi recouper avec le document imprime.
     */
    @Transactional(readOnly = true)
    public VerificationCertificat verifier(String numero) {
        Optional<Certificat> trouve = numero == null ? Optional.empty() : certificats.findByNumero(numero.trim());
        if (trouve.isEmpty()) {
            return new VerificationCertificat(false, numero, null, null, null);
        }
        Certificat c = trouve.get();
        return new VerificationCertificat(true, c.getNumero(), initiales(c.getParticipant().getNom()),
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

    // ---------------------------------------------------------------- interne (verrou de l'evenement deja pris)

    private int creerManquants(Evenement evenement) {
        int crees = 0;
        for (Utilisateur present : billets.participantsAvecBilletEtReservation(
                evenement, StatutBillet.UTILISE, StatutReservation.CONFIRMEE)) {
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
            crees++;
        }
        return crees;
    }

    private boolean estTermine(Evenement evenement) {
        return evenement.getStatut() == StatutEvenement.TERMINE
                || (evenement.getDateFin() != null && !evenement.getDateFin().isAfter(LocalDateTime.now()));
    }

    private void verifierDroits(Evenement evenement, Utilisateur demandeur) {
        boolean proprietaire = evenement.getOrganisateur().getId().equals(demandeur.getId());
        if (!proprietaire && demandeur.getRole() != Role.ADMINISTRATEUR) {
            throw ApiException.interdit("Seul l'organisateur de l'evenement peut gerer les certificats");
        }
    }

    /** 12 caracteres aleatoires : un numero ne se devine pas par essais successifs. */
    private String nouveauNumero(Evenement evenement, Utilisateur participant) {
        String hasard = UUID.randomUUID().toString().replace("-", "").substring(0, 12).toUpperCase();
        return "EF-" + evenement.getId() + "-" + participant.getId() + "-" + hasard;
    }

    /** « Sara El Amrani » devient « S. E. A. ». */
    static String initiales(String nom) {
        if (nom == null || nom.isBlank()) {
            return null;
        }
        StringBuilder initiales = new StringBuilder();
        for (String mot : nom.trim().split("\\s+")) {
            if (initiales.length() > 0) {
                initiales.append(' ');
            }
            initiales.append(mot.substring(0, mot.offsetByCodePoints(0, 1)).toUpperCase()).append('.');
        }
        return initiales.toString();
    }
}
