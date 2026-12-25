package com.eventflow.service;

import com.eventflow.domain.Avis;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.AvisRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Avis et notes sur les evenements (BF-24). */
@Service
public class AvisService {

    static final int COMMENTAIRE_MAX = 1000;

    private final AvisRepository avis;
    private final EvenementRepository evenements;
    private final ReservationRepository reservations;
    private final boolean evenementTermineRequis;

    public AvisService(AvisRepository avis,
                       EvenementRepository evenements,
                       ReservationRepository reservations,
                       @Value("${eventflow.avis.evenement-termine-requis:true}") boolean evenementTermineRequis) {
        this.avis = avis;
        this.evenements = evenements;
        this.reservations = reservations;
        this.evenementTermineRequis = evenementTermineRequis;
    }

    /** Commentaire sans espaces superflus, null s'il est vide. */
    private String nettoyerCommentaire(String commentaire) {
        String texte = commentaire == null ? null : commentaire.trim();
        if (texte == null || texte.isEmpty()) {
            return null;
        }
        if (texte.length() > COMMENTAIRE_MAX) {
            throw ApiException.demandeInvalide("Commentaire trop long (" + COMMENTAIRE_MAX + " caracteres maximum)");
        }
        return texte;
    }

    private void verifierParticipation(Utilisateur utilisateur, Long evenementId) {
        boolean aParticipe = reservations.findByParticipantOrderByDateReservationDesc(utilisateur).stream()
                .anyMatch(r -> r.getStatut() == StatutReservation.CONFIRMEE
                        && r.getEvenement().getId().equals(evenementId));
        if (!aParticipe) {
            throw ApiException.interdit("Seuls les participants a l'evenement peuvent donner leur avis");
        }
    }

    /**
     * Cree ou remplace l'avis de l'utilisateur. Il faut avoir une reservation confirmee et,
     * par defaut, que l'evenement soit termine.
     */
    @Transactional
    public Avis laisser(Utilisateur utilisateur, Long evenementId, int note, String commentaire) {
        if (note < 1 || note > 5) {
            throw ApiException.demandeInvalide("La note doit etre comprise entre 1 et 5");
        }
        String texte = nettoyerCommentaire(commentaire);

        Evenement e = evenements.findById(evenementId)
                .filter(ev -> ev.getStatut() == StatutEvenement.APPROUVE
                        || ev.getStatut() == StatutEvenement.TERMINE)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));

        if (evenementTermineRequis && e.getDateFin().isAfter(LocalDateTime.now())) {
            throw ApiException.demandeInvalide("Vous pourrez donner votre avis une fois l'evenement termine");
        }

        verifierParticipation(utilisateur, evenementId);

        Avis a = avis.findByUtilisateurAndEvenementId(utilisateur, evenementId).orElseGet(Avis::new);
        a.setUtilisateur(utilisateur);
        a.setEvenement(e);
        a.setNote(note);
        a.setCommentaire(texte);
        a.setDateCreation(LocalDateTime.now());
        return avis.save(a);
    }

    /** Suppression idempotente de son propre avis. */
    @Transactional
    public boolean supprimer(Utilisateur utilisateur, Long evenementId) {
        avis.findByUtilisateurAndEvenementId(utilisateur, evenementId).ifPresent(avis::delete);
        return true;
    }

    @Transactional(readOnly = true)
    public List<Avis> lister(Long evenementId) {
        return avis.findByEvenementIdOrderByDateCreationDesc(evenementId);
    }

    /** Moyenne arrondie a une decimale, ou null s'il n'y a aucun avis. */
    @Transactional(readOnly = true)
    public Double moyenne(Long evenementId) {
        Double m = avis.moyenne(evenementId);
        return m == null ? null : Math.round(m * 10.0) / 10.0;
    }

    @Transactional(readOnly = true)
    public int nombre(Long evenementId) {
        return (int) avis.countByEvenementId(evenementId);
    }
}
