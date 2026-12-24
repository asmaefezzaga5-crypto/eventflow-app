package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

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
        assertNotNull(billet.getDateValidation());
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
        // Le resultat est desormais precis : ANNULE (et non plus INVALIDE).
        assertFalse(r.accepte());
        assertEquals(ResultatScan.ANNULE, r.resultat());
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
        // Aucune information sur le billet d'un autre evenement n'est divulguee.
        assertNull(r.participantNom());
        assertNull(r.billet());
    }

    @Test
    void un_billet_d_un_evenement_termine_expire() {
        evenement.setDateFin(LocalDateTime.now().minusMinutes(5));
        ResultatValidation r = service.valider(billet.getCodeQR(), 10L, organisateur);

        // Le resultat est desormais precis : EVENEMENT_TERMINE (et non plus INVALIDE).
        assertEquals(ResultatScan.EVENEMENT_TERMINE, r.resultat());
        assertEquals(StatutBillet.EXPIRE, billet.getStatut());
    }

    @Test
    void un_autre_organisateur_ne_peut_pas_scanner() {
        Utilisateur intrus = new Utilisateur();
        intrus.setId(50L);
        intrus.setRole(Role.ORGANISATEUR);

        ResultatValidation r = service.valider(billet.getCodeQR(), 10L, intrus);

        // Refus structure (EVENEMENT_NON_AUTORISE) au lieu d'une exception.
        assertFalse(r.accepte());
        assertEquals(ResultatScan.EVENEMENT_NON_AUTORISE, r.resultat());
        assertEquals(StatutBillet.VALIDE, billet.getStatut());
        assertNull(r.participantNom());
        assertNull(r.billet());
        verify(billets, never()).findByCodeQRForUpdate(any());
    }

    // ---- Nouveaux cas ----

    @Test
    void un_administrateur_ne_peut_pas_valider() {
        Utilisateur admin = new Utilisateur();
        admin.setId(99L);
        admin.setRole(Role.ADMINISTRATEUR);

        assertThrows(ApiException.class, () -> service.valider(billet.getCodeQR(), 10L, admin));
        assertEquals(StatutBillet.VALIDE, billet.getStatut());
    }

    @Test
    void un_participant_ne_peut_pas_valider() {
        assertThrows(ApiException.class, () -> service.valider(billet.getCodeQR(), 10L, participant));
        assertEquals(StatutBillet.VALIDE, billet.getStatut());
    }

    @Test
    void un_evenement_inexistant_leve_une_erreur_introuvable() {
        assertThrows(ApiException.class, () -> service.valider(billet.getCodeQR(), 404L, organisateur));
    }

    @Test
    void un_code_null_ou_vide_est_invalide() {
        assertEquals(ResultatScan.INVALIDE, service.valider(null, 10L, organisateur).resultat());
        assertEquals(ResultatScan.INVALIDE, service.valider("", 10L, organisateur).resultat());
        assertEquals(ResultatScan.INVALIDE, service.valider("n'importe quoi", 10L, organisateur).resultat());
        assertEquals(StatutBillet.VALIDE, billet.getStatut());
    }

    @Test
    void un_evenement_annule_refuse_le_scan() {
        evenement.setStatut(StatutEvenement.ANNULE);
        ResultatValidation r = service.valider(billet.getCodeQR(), 10L, organisateur);

        assertEquals(ResultatScan.ANNULE, r.resultat());
        assertEquals(StatutBillet.VALIDE, billet.getStatut());
    }

    @Test
    void un_evenement_au_statut_termine_refuse_le_scan() {
        evenement.setStatut(StatutEvenement.TERMINE);
        ResultatValidation r = service.valider(billet.getCodeQR(), 10L, organisateur);

        assertEquals(ResultatScan.EVENEMENT_TERMINE, r.resultat());
        assertEquals(StatutBillet.VALIDE, billet.getStatut());
    }

    @Test
    void un_billet_deja_expire_renvoie_evenement_termine() {
        billet.setStatut(StatutBillet.EXPIRE);
        ResultatValidation r = service.valider(billet.getCodeQR(), 10L, organisateur);

        assertEquals(ResultatScan.EVENEMENT_TERMINE, r.resultat());
        assertFalse(r.accepte());
    }

    @Test
    void un_billet_deja_utilise_sur_un_evenement_termine_reste_deja_utilise() {
        service.valider(billet.getCodeQR(), 10L, organisateur);
        evenement.setDateFin(LocalDateTime.now().minusMinutes(5));

        ResultatValidation r = service.valider(billet.getCodeQR(), 10L, organisateur);

        assertEquals(ResultatScan.DEJA_UTILISE, r.resultat());
    }

    @Test
    void un_refus_ne_modifie_jamais_le_billet_valide() {
        billet.setStatut(StatutBillet.UTILISE);
        billet.setDateValidation(LocalDateTime.of(2026, 1, 1, 10, 0));
        service.valider(billet.getCodeQR(), 10L, organisateur);

        assertEquals(LocalDateTime.of(2026, 1, 1, 10, 0), billet.getDateValidation());
        verify(billets, never()).save(any(Billet.class));
    }
}
