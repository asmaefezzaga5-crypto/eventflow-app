package com.eventflow.repository;

import com.eventflow.domain.Favori;
import com.eventflow.domain.Utilisateur;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

public interface FavoriRepository extends JpaRepository<Favori, Long> {

    List<Favori> findByUtilisateurOrderByDateAjoutDesc(Utilisateur utilisateur);

    boolean existsByUtilisateurAndEvenementId(Utilisateur utilisateur, Long evenementId);

    Optional<Favori> findByUtilisateurAndEvenementId(Utilisateur utilisateur, Long evenementId);
}
