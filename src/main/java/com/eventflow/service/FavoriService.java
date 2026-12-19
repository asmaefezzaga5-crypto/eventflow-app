package com.eventflow.service;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.Favori;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.FavoriRepository;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Favoris d'un utilisateur (BF-10). */
@Service
public class FavoriService {

    private final FavoriRepository favoris;
    private final EvenementRepository evenements;

    public FavoriService(FavoriRepository favoris, EvenementRepository evenements) {
        this.favoris = favoris;
        this.evenements = evenements;
    }

    /** Ajout idempotent : ajouter deux fois le meme evenement ne cree pas de doublon. */
    @Transactional
    public boolean ajouter(Utilisateur utilisateur, Long evenementId) {
        Evenement e = evenements.findById(evenementId)
                .filter(ev -> ev.getStatut() == StatutEvenement.APPROUVE)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        if (!favoris.existsByUtilisateurAndEvenementId(utilisateur, evenementId)) {
            Favori f = new Favori();
            f.setUtilisateur(utilisateur);
            f.setEvenement(e);
            favoris.save(f);
        }
        return true;
    }

    /** Retrait idempotent : retirer un evenement absent des favoris est sans effet. */
    @Transactional
    public boolean retirer(Utilisateur utilisateur, Long evenementId) {
        favoris.findByUtilisateurAndEvenementId(utilisateur, evenementId).ifPresent(favoris::delete);
        return true;
    }

    @Transactional(readOnly = true)
    public List<Evenement> lister(Utilisateur utilisateur) {
        return favoris.findByUtilisateurOrderByDateAjoutDesc(utilisateur).stream()
                .map(Favori::getEvenement)
                .filter(e -> e.getStatut() == StatutEvenement.APPROUVE)
                .toList();
    }
}
