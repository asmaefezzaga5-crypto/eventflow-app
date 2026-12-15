package com.eventflow.repository;

import com.eventflow.domain.Certificat;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Utilisateur;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

public interface CertificatRepository extends JpaRepository<Certificat, Long> {

    Optional<Certificat> findByNumero(String numero);

    Optional<Certificat> findByParticipantAndEvenement(Utilisateur participant, Evenement evenement);

    List<Certificat> findByParticipantOrderByDateGenerationDesc(Utilisateur participant);

    List<Certificat> findByEvenementOrderByIdAsc(Evenement evenement);
}
