package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;

import com.eventflow.domain.Certificat;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.VerificationCertificat;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.CertificatRepository;
import com.eventflow.repository.EvenementRepository;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class CertificatServiceTest {

    @Mock
    private CertificatRepository certificats;
    @Mock
    private EvenementRepository evenements;
    @Mock
    private BilletRepository billets;
    @Mock
    private NotificationService notifications;

    private final CertificatPdfService pdfService = new CertificatPdfService();

    private CertificatService service;
    private Utilisateur organisateur;
    private Utilisateur sara;
    private Utilisateur omar;
    private Evenement evenement;

    @BeforeEach
    void preparer() {
        service = new CertificatService(certificats, evenements, billets, notifications, pdfService, true);

        organisateur = new Utilisateur();
        organisateur.setId(1L);
        organisateur.setNom("Ilham");
        organisateur.setRole(Role.ORGANISATEUR);
        sara = new Utilisateur();
        sara.setId(2L);
        sara.setNom("Sara");
        sara.setRole(Role.PARTICIPANT);
        omar = new Utilisateur();
        omar.setId(3L);
        omar.setNom("Omar");
        omar.setRole(Role.PARTICIPANT);

        evenement = new Evenement();
        evenement.setId(10L);
        evenement.setTitre("Conference IA");
        evenement.setOrganisateur(organisateur);
        evenement.setDateDebut(LocalDateTime.now().minusHours(3));
        evenement.setDateFin(LocalDateTime.now().minusHours(1));

        lenient().when(evenements.findById(10L)).thenReturn(Optional.of(evenement));
        lenient().when(billets.participantsAvecStatut(evenement, StatutBillet.UTILISE)).thenReturn(List.of(sara, omar));
        lenient().when(certificats.save(any(Certificat.class))).thenAnswer(inv -> inv.getArgument(0));
        lenient().when(certificats.findByEvenementOrderByIdAsc(evenement)).thenReturn(List.of());
    }

    @Test
    void un_certificat_est_genere_pour_chaque_participant_present() {
        service.genererPourEvenement(10L, organisateur);
        verify(certificats, times(2)).save(any(Certificat.class));
    }

    @Test
    void un_certificat_existant_n_est_pas_duplique() {
        Certificat existant = new Certificat();
        lenient().when(certificats.findByParticipantAndEvenement(sara, evenement)).thenReturn(Optional.of(existant));

        service.genererPourEvenement(10L, organisateur);

        verify(certificats, times(1)).save(any(Certificat.class));
    }

    @Test
    void les_certificats_sont_refuses_avant_le_debut_de_l_evenement() {
        evenement.setDateDebut(LocalDateTime.now().plusDays(1));
        assertThrows(ApiException.class, () -> service.genererPourEvenement(10L, organisateur));
    }

    @Test
    void un_autre_organisateur_ne_peut_pas_generer_les_certificats() {
        Utilisateur intrus = new Utilisateur();
        intrus.setId(99L);
        intrus.setRole(Role.ORGANISATEUR);
        assertThrows(ApiException.class, () -> service.genererPourEvenement(10L, intrus));
    }

    @Test
    void la_verification_reconnait_un_certificat_authentique() {
        Certificat c = new Certificat();
        c.setNumero("EF-10-2-ABC12345");
        c.setParticipant(sara);
        c.setEvenement(evenement);
        lenient().when(certificats.findByNumero("EF-10-2-ABC12345")).thenReturn(Optional.of(c));

        VerificationCertificat v = service.verifier("EF-10-2-ABC12345");
        assertTrue(v.valide());
        assertEquals("Sara", v.participantNom());
        assertEquals("Conference IA", v.evenementTitre());

        assertFalse(service.verifier("INCONNU").valide());
    }

    @Test
    void le_pdf_n_est_accessible_qu_au_titulaire_a_l_organisateur_ou_a_l_admin() {
        Certificat c = new Certificat();
        c.setNumero("EF-10-2-ABC12345");
        c.setParticipant(sara);
        c.setEvenement(evenement);
        lenient().when(certificats.findByNumero("EF-10-2-ABC12345")).thenReturn(Optional.of(c));

        assertTrue(service.pdf("EF-10-2-ABC12345", sara).length > 0);
        assertTrue(service.pdf("EF-10-2-ABC12345", organisateur).length > 0);
        assertThrows(ApiException.class, () -> service.pdf("EF-10-2-ABC12345", omar));
    }
}
