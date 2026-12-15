package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.eventflow.domain.Certificat;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Utilisateur;
import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import org.junit.jupiter.api.Test;

class CertificatPdfServiceTest {

    @Test
    void le_certificat_est_un_vrai_document_pdf() {
        Utilisateur organisateur = new Utilisateur();
        organisateur.setNom("Ilham");
        Utilisateur participant = new Utilisateur();
        participant.setNom("Sara El Amrani");

        Evenement evenement = new Evenement();
        evenement.setTitre("Conférence sur l'intelligence artificielle");
        evenement.setVille("Tétouan");
        evenement.setOrganisateur(organisateur);
        evenement.setDateDebut(LocalDateTime.of(2027, 1, 20, 18, 30));
        evenement.setDateFin(LocalDateTime.of(2027, 1, 20, 21, 0));

        Certificat certificat = new Certificat();
        certificat.setNumero("EF-1-2-ABCD1234");
        certificat.setParticipant(participant);
        certificat.setEvenement(evenement);

        byte[] pdf = new CertificatPdfService().generer(certificat);

        assertTrue(pdf.length > 500);
        assertEquals("%PDF", new String(pdf, 0, 4, StandardCharsets.US_ASCII));
    }
}
