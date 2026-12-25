package com.eventflow.service;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.ResultatScan;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.ResultatValidation;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EvenementRepository;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.Optional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Validation d'un billet scanne (BF-17, BF-18).
 *
 * <p>Ordre des controles : role de l'utilisateur, propriete de l'evenement (lue en base, jamais
 * fournie par le client), etat de l'evenement, authenticite de la signature, existence du billet
 * (sous verrou en ecriture), appartenance du billet a l'evenement, puis statut du billet.
 * Les refus metier sont renvoyes comme resultats structures et non comme exceptions : une exception
 * annulerait la transaction (et donc le passage a EXPIRE). Seuls les acces interdits (role) ou
 * un evenement inexistant levent une erreur GraphQL.
 */
@Service
public class BilletService {

    private static final DateTimeFormatter FORMAT_DATE = DateTimeFormatter.ofPattern("dd/MM/yyyy 'a' HH:mm");

    private final BilletRepository billets;
    private final EvenementRepository evenements;
    private final QrCodeService qrCodes;

    public BilletService(BilletRepository billets, EvenementRepository evenements, QrCodeService qrCodes) {
        this.billets = billets;
        this.evenements = evenements;
        this.qrCodes = qrCodes;
    }

    @Transactional
    public ResultatValidation valider(String codeQR, Long evenementId, Utilisateur organisateur) {
        // Seul le role ORGANISATEUR valide des billets (l'administrateur n'est pas autorise).
        if (organisateur.getRole() != Role.ORGANISATEUR) {
            throw ApiException.interdit("Seuls les organisateurs peuvent valider des billets");
        }
        Evenement evenement = evenements.findById(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));

        ResultatValidation refusPrealable = controlerAvantLecture(evenement, organisateur, codeQR);
        if (refusPrealable != null) {
            return refusPrealable;
        }

        // Verrou en ecriture : deux scans simultanes du meme billet sont serialises.
        Optional<Billet> trouve = billets.findByCodeQRForUpdate(codeQR);
        if (trouve.isEmpty()) {
            return refus(ResultatScan.INVALIDE, "Billet inconnu", null);
        }
        Billet billet = trouve.get();
        if (!billet.getReservation().getEvenement().getId().equals(evenementId)) {
            // Aucune information sur le billet n'est renvoyee : il peut appartenir a un autre organisateur.
            return refus(ResultatScan.INVALIDE, "Billet d'un autre evenement", null);
        }

        ResultatValidation refusStatut = controlerStatut(billet);
        if (refusStatut != null) {
            return refusStatut;
        }

        // statut VALIDE
        if (evenement.getDateFin().isBefore(LocalDateTime.now())) {
            billet.setStatut(StatutBillet.EXPIRE);
            billets.save(billet);
            return refus(ResultatScan.EVENEMENT_TERMINE, "Billet expire : l'evenement est termine", billet);
        }
        billet.setStatut(StatutBillet.UTILISE);
        billet.setDateValidation(LocalDateTime.now());
        billet.setValidePar(organisateur);
        billets.save(billet);
        return new ResultatValidation(true, ResultatScan.VALIDE, "Billet valide",
                billet.getReservation().getParticipant().getNom(), billet);
    }

    /** Refus lie a l'evenement ou au code, ou null si la lecture peut continuer. */
    private ResultatValidation controlerAvantLecture(Evenement evenement, Utilisateur organisateur, String codeQR) {
        // Le proprietaire vient de la base : on ne fait jamais confiance au client.
        if (!evenement.getOrganisateur().getId().equals(organisateur.getId())) {
            return refus(ResultatScan.EVENEMENT_NON_AUTORISE,
                    "Cet evenement n'est pas gere par votre compte", null);
        }
        if (evenement.getStatut() == StatutEvenement.ANNULE) {
            return refus(ResultatScan.ANNULE, "Evenement annule", null);
        }
        if (evenement.getStatut() == StatutEvenement.TERMINE) {
            return refus(ResultatScan.EVENEMENT_TERMINE, "Evenement termine", null);
        }
        if (codeQR == null || !qrCodes.estAuthentique(codeQR)) {
            return refus(ResultatScan.INVALIDE, "Billet falsifie ou illisible", null);
        }
        return null;
    }

    /** Refus lie au statut du billet, ou null s'il est encore valide. */
    private ResultatValidation controlerStatut(Billet billet) {
        return switch (billet.getStatut()) {
            case ANNULE -> refus(ResultatScan.ANNULE, "Billet annule", billet);
            case EXPIRE -> refus(ResultatScan.EVENEMENT_TERMINE, "Billet expire : l'evenement est termine", billet);
            case UTILISE -> refus(ResultatScan.DEJA_UTILISE, "Deja utilise" + quand(billet), billet);
            default -> null;
        };
    }

    private String quand(Billet billet) {
        return billet.getDateValidation() == null ? "" : " le " + FORMAT_DATE.format(billet.getDateValidation());
    }

    private ResultatValidation refus(ResultatScan resultat, String motif, Billet billet) {
        String nom = billet == null ? null : billet.getReservation().getParticipant().getNom();
        return new ResultatValidation(false, resultat, motif, nom, billet);
    }
}
