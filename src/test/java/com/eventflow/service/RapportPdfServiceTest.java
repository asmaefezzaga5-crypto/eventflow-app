package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.eventflow.domain.Categorie;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.ParticipantEvenement;
import com.eventflow.dto.StatistiquesEvenement;
import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import java.util.List;
import org.junit.jupiter.api.Test;

class RapportPdfServiceTest {

    @Test
    void le_rapport_est_un_vrai_document_pdf() {
        Utilisateur organisateur = new Utilisateur();
        organisateur.setNom("Ilham");
        Utilisateur sara = new Utilisateur();
        sara.setNom("Sara");
        sara.setEmail("sara@test.ma");

        Evenement evenement = new Evenement();
        evenement.setTitre("Conférence sur l'intelligence artificielle");
        evenement.setCategorie(new Categorie("Universitaire", "test"));
        evenement.setVille("Tétouan");
        evenement.setAdresse("FST");
        evenement.setStatut(StatutEvenement.APPROUVE);
        evenement.setOrganisateur(organisateur);
        evenement.setDateDebut(LocalDateTime.of(2027, 1, 20, 18, 30));
        evenement.setDateFin(LocalDateTime.of(2027, 1, 20, 21, 0));

        StatistiquesEvenement stats = new StatistiquesEvenement(100, 40, 10, 60, 40.0, 25.0, 3);
        List<ParticipantEvenement> participants = List.of(
                new ParticipantEvenement(1L, sara, 2, 1, LocalDateTime.now()));

        byte[] pdf = new RapportPdfService().generer(evenement, stats, participants);

        assertTrue(pdf.length > 800);
        assertEquals("%PDF", new String(pdf, 0, 4, StandardCharsets.US_ASCII));
    }
}
