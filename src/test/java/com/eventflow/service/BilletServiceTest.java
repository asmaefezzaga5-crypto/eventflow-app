package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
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
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class BilletServiceTest {

    @Mock
    private BilletRepository billets;
    @Mock
    private EvenementRepository evenements;

    private QrCodeService qr;
    private BilletService service;
    private Utilisateur organisateur;
    private Utilisateur participant;
    private Evenement evenement;
    private Billet billet;

    @BeforeEach
    void preparer() {
        qr = new QrCodeService("MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY=");
        service = new BilletService(billets, evenements, qr);

        organisateur = new Utilisateur();
        organisateur.setId(1L);
        organisateur.setRole(Role.ORGANISATEUR);

        participant = new Utilisateur();
        participant.setId(2L);
        participant.setNom("Sara");
        participant.setRole(Role.PARTICIPANT);

        evenement = new Evenement();
        evenement.setId(10L);
        evenement.setOrganisateur(organisateur);
        evenement.setStatut(StatutEvenement.APPROUVE);
        evenement.setDateDebut(LocalDateTime.now().minusHours(1));
        evenement.setDateFin(LocalDateTime.now().plusHours(2));

        Reservation reservation = new Reservation();
        reservation.setId(5L);
        reservation.setParticipant(participant);
        reservation.setEvenement(evenement);
        reservation.setNombrePlaces(1);

        billet = new Billet();
        billet.setId(100L);
        billet.setReservation(reservation);
        billet.setCodeQR(qr.generer());

        lenient().when(evenements.findById(10L)).thenReturn(Optional.of(evenement));
        lenient().when(billets.findByCodeQRForUpdate(billet.getCodeQR())).thenReturn(Optional.of(billet));
        lenient().when(billets.save(any(Billet.class))).thenAnswer(inv -> inv.getArgument(0));
    }

    @Test
    void un_billet_valide_est_accepte_puis_marque_utilise() {
        ResultatValidation r = service.valider(billet.getCodeQR(), 10L, organisateur);

        assertTrue(r.accepte());
        assertEquals(ResultatScan.VALIDE, r.resultat());
        assertEquals("Sara", r.participantNom());
        assertEquals(StatutBillet.UTILISE, billet.getStatut());
        assertEquals(organisateur, billet.getValidePar());
    }

    @Test
    void le_second_scan_du_meme_billet_est_refuse() {
        service.valider(billet.getCodeQR(), 10L, organisateur);
        ResultatValidation second = service.valider(billet.getCodeQR(), 10L, organisateur);

        assertFalse(second.accepte());
        assertEquals(ResultatScan.DEJA_UTILISE, second.resultat());
    }

    @Test
    void un_code_falsifie_est_invalide() {
        String code = billet.getCodeQR();
        char dernier = code.charAt(code.length() - 1);
        String falsifie = code.substring(0, code.length() - 1) + (dernier == 'A' ? 'B' : 'A');

        ResultatValidation r = service.valider(falsifie, 10L, organisateur);

        assertEquals(ResultatScan.INVALIDE, r.resultat());
        assertEquals(StatutBillet.VALIDE, billet.getStatut());
    }

    @Test
    void un_code_authentique_mais_inconnu_est_invalide() {
        ResultatValidation r = service.valider(qr.generer(), 10L, organisateur);
        assertEquals(ResultatScan.INVALIDE, r.resultat());
    }

    @Test
    void un_billet_annule_est_invalide() {
        billet.setStatut(StatutBillet.ANNULE);
        ResultatValidation r = service.valider(billet.getCodeQR(), 10L, organisateur);
        assertEquals(ResultatScan.INVALIDE, r.resultat());
    }

    @Test
    void un_billet_d_un_autre_evenement_est_invalide() {
        Evenement autre = new Evenement();
        autre.setId(11L);
        autre.setOrganisateur(organisateur);
        autre.setStatut(StatutEvenement.APPROUVE);
        autre.setDateFin(LocalDateTime.now().plusHours(2));
        lenient().when(evenements.findById(11L)).thenReturn(Optional.of(autre));

        ResultatValidation r = service.valider(billet.getCodeQR(), 11L, organisateur);

        assertEquals(ResultatScan.INVALIDE, r.resultat());
        assertEquals(StatutBillet.VALIDE, billet.getStatut());
    }

    @Test
    void un_billet_d_un_evenement_termine_expire() {
        evenement.setDateFin(LocalDateTime.now().minusMinutes(5));
        ResultatValidation r = service.valider(billet.getCodeQR(), 10L, organisateur);

        assertEquals(ResultatScan.INVALIDE, r.resultat());
        assertEquals(StatutBillet.EXPIRE, billet.getStatut());
    }

    @Test
    void un_autre_organisateur_ne_peut_pas_scanner() {
        Utilisateur intrus = new Utilisateur();
        intrus.setId(50L);
        intrus.setRole(Role.ORGANISATEUR);

        assertThrows(ApiException.class, () -> service.valider(billet.getCodeQR(), 10L, intrus));
    }
}
