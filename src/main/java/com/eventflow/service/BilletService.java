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

/** Validation d'un billet scanne : valide, deja utilise ou invalide (BF-17, BF-18). */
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
        Evenement evenement = evenements.findById(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        boolean proprietaire = evenement.getOrganisateur().getId().equals(organisateur.getId());
        if (!proprietaire && organisateur.getRole() != Role.ADMINISTRATEUR) {
            throw ApiException.interdit("Vous ne pouvez scanner que les billets de vos evenements");
        }
        if (evenement.getStatut() == StatutEvenement.ANNULE) {
            return refus(ResultatScan.INVALIDE, "Evenement annule", null);
        }
        if (!qrCodes.estAuthentique(codeQR)) {
            return refus(ResultatScan.INVALIDE, "Billet falsifie ou illisible", null);
        }

        Optional<Billet> trouve = billets.findByCodeQRForUpdate(codeQR);
        if (trouve.isEmpty()) {
            return refus(ResultatScan.INVALIDE, "Billet inconnu", null);
        }
        Billet billet = trouve.get();
        if (!billet.getReservation().getEvenement().getId().equals(evenementId)) {
            return refus(ResultatScan.INVALIDE, "Billet d'un autre evenement", null);
        }

        switch (billet.getStatut()) {
            case ANNULE:
                return refus(ResultatScan.INVALIDE, "Billet annule", billet);
            case EXPIRE:
                return refus(ResultatScan.INVALIDE, "Billet expire", billet);
            case UTILISE:
                return refus(ResultatScan.DEJA_UTILISE,
                        "Deja utilise le " + FORMAT_DATE.format(billet.getDateValidation()), billet);
            default:
                break;
        }

        // statut VALIDE
        if (evenement.getDateFin().isBefore(LocalDateTime.now())) {
            billet.setStatut(StatutBillet.EXPIRE);
            billets.save(billet);
            return refus(ResultatScan.INVALIDE, "Billet expire : l'evenement est termine", billet);
        }
        billet.setStatut(StatutBillet.UTILISE);
        billet.setDateValidation(LocalDateTime.now());
        billet.setValidePar(organisateur);
        billets.save(billet);
        return new ResultatValidation(true, ResultatScan.VALIDE, "Billet valide",
                billet.getReservation().getParticipant().getNom(), billet);
    }

    private ResultatValidation refus(ResultatScan resultat, String motif, Billet billet) {
        String nom = billet == null ? null : billet.getReservation().getParticipant().getNom();
        return new ResultatValidation(false, resultat, motif, nom, billet);
    }
}
