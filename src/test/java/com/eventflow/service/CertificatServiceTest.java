package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;

import com.eventflow.domain.Certificat;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.EligibiliteCertificats;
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
import org.mockito.ArgumentCaptor;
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

        // ADAPTE : la generation prend le verrou de l'evenement (findByIdForUpdate)
        lenient().when(evenements.findByIdForUpdate(10L)).thenReturn(Optional.of(evenement));
        lenient().when(evenements.findById(10L)).thenReturn(Optional.of(evenement));
        // ADAPTE : eligible = billet UTILISE ET reservation CONFIRMEE (nouvelle requete du depot)
        lenient().when(billets.participantsAvecBilletEtReservation(evenement, StatutBillet.UTILISE,
                StatutReservation.CONFIRMEE)).thenReturn(List.of(sara, omar));
        lenient().when(certificats.save(any(Certificat.class))).thenAnswer(inv -> inv.getArgument(0));
        lenient().when(certificats.findByEvenementOrderByIdAsc(evenement)).thenReturn(List.of());
    }

    private Certificat certificat(String numero, Utilisateur participant) {
        Certificat c = new Certificat();
        c.setNumero(numero);
        c.setParticipant(participant);
        c.setEvenement(evenement);
        return c;
    }

    // ------------------------------------------------ tests d'origine (assertions adaptees signalees)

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
        // ADAPTE : la date de fin suit desormais la date de debut (la regle porte sur la FIN de l'evenement)
        evenement.setDateDebut(LocalDateTime.now().plusDays(1));
        evenement.setDateFin(LocalDateTime.now().plusDays(1).plusHours(2));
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
        Certificat c = certificat("EF-10-2-ABC12345", sara);
        lenient().when(certificats.findByNumero("EF-10-2-ABC12345")).thenReturn(Optional.of(c));

        VerificationCertificat v = service.verifier("EF-10-2-ABC12345");
        assertTrue(v.valide());
        // ADAPTE : la verification publique ne revele plus que les initiales du participant
        assertEquals("S.", v.participantNom());
        assertEquals("Conference IA", v.evenementTitre());

        assertFalse(service.verifier("INCONNU").valide());
    }

    @Test
    void le_pdf_n_est_accessible_qu_au_titulaire_a_l_organisateur_ou_a_l_admin() {
        Certificat c = certificat("EF-10-2-ABC12345", sara);
        lenient().when(certificats.findByNumero("EF-10-2-ABC12345")).thenReturn(Optional.of(c));

        assertTrue(service.pdf("EF-10-2-ABC12345", sara).length > 0);
        assertTrue(service.pdf("EF-10-2-ABC12345", organisateur).length > 0);
        assertThrows(ApiException.class, () -> service.pdf("EF-10-2-ABC12345", omar));
    }

    // ------------------------------------------------ nouvelles regles

    @Test
    void un_evenement_commence_mais_pas_termine_ne_delivre_pas_de_certificat() {
        evenement.setDateDebut(LocalDateTime.now().minusHours(1));
        evenement.setDateFin(LocalDateTime.now().plusHours(1));

        assertThrows(ApiException.class, () -> service.genererPourEvenement(10L, organisateur));
        verify(certificats, never()).save(any(Certificat.class));
    }

    @Test
    void un_evenement_annule_ne_delivre_pas_de_certificat() {
        evenement.setStatut(StatutEvenement.ANNULE);
        assertThrows(ApiException.class, () -> service.genererPourEvenement(10L, organisateur));
        verify(certificats, never()).save(any(Certificat.class));
    }

    @Test
    void la_regle_de_fin_peut_etre_desactivee_par_configuration() {
        CertificatService souple = new CertificatService(certificats, evenements, billets, notifications, pdfService, false);
        evenement.setDateDebut(LocalDateTime.now().minusHours(1));
        evenement.setDateFin(LocalDateTime.now().plusHours(1));

        souple.genererPourEvenement(10L, organisateur);

        verify(certificats, times(2)).save(any(Certificat.class));
    }

    @Test
    void la_generation_prend_le_verrou_de_l_evenement_et_n_utilise_que_les_participants_eligibles() {
        service.genererPourEvenement(10L, organisateur);

        verify(evenements).findByIdForUpdate(10L);
        verify(evenements, never()).findById(10L);
        verify(billets).participantsAvecBilletEtReservation(evenement, StatutBillet.UTILISE, StatutReservation.CONFIRMEE);
    }

    @Test
    void les_participants_non_eligibles_n_obtiennent_rien() {
        // absent (billet non scanne) ou reservation annulee : la requete d'eligibilite ne les renvoie pas
        lenient().when(billets.participantsAvecBilletEtReservation(evenement, StatutBillet.UTILISE,
                StatutReservation.CONFIRMEE)).thenReturn(List.of(sara));

        service.genererPourEvenement(10L, organisateur);

        ArgumentCaptor<Certificat> sauves = ArgumentCaptor.forClass(Certificat.class);
        verify(certificats, times(1)).save(sauves.capture());
        assertEquals(sara, sauves.getValue().getParticipant());
    }

    @Test
    void chaque_certificat_a_un_numero_unique_de_12_caracteres_aleatoires_et_le_participant_est_notifie() {
        service.genererPourEvenement(10L, organisateur);

        ArgumentCaptor<Certificat> sauves = ArgumentCaptor.forClass(Certificat.class);
        verify(certificats, times(2)).save(sauves.capture());
        String premier = sauves.getAllValues().get(0).getNumero();
        String second = sauves.getAllValues().get(1).getNumero();
        assertTrue(premier.matches("EF-10-2-[0-9A-F]{12}"), premier);
        assertTrue(second.matches("EF-10-3-[0-9A-F]{12}"), second);
        verify(notifications).notifier(eq(sara), eq(TypeNotification.CONFIRMATION), anyString(), anyString());
        verify(notifications).notifier(eq(omar), eq(TypeNotification.CONFIRMATION), anyString(), anyString());
    }

    @Test
    void la_verification_ne_revele_que_les_initiales() {
        Utilisateur longNom = new Utilisateur();
        longNom.setId(4L);
        longNom.setNom("Sara El Amrani");
        Certificat c = certificat("EF-10-4-ABCDEF123456", longNom);
        lenient().when(certificats.findByNumero("EF-10-4-ABCDEF123456")).thenReturn(Optional.of(c));

        VerificationCertificat v = service.verifier("EF-10-4-ABCDEF123456");

        assertEquals("S. E. A.", v.participantNom());
        assertFalse(v.participantNom().contains("Amrani"));
        assertEquals("S. E. A.", CertificatService.initiales("  sara   el amrani "));
        assertNull(CertificatService.initiales("  "));
        assertNull(CertificatService.initiales(null));
    }

    @Test
    void un_numero_inconnu_ou_vide_ne_revele_aucune_donnee() {
        VerificationCertificat inconnu = service.verifier("EF-0-0-INCONNU");
        assertFalse(inconnu.valide());
        assertNull(inconnu.participantNom());
        assertNull(inconnu.evenementTitre());
        assertNull(inconnu.dateGeneration());
        assertFalse(service.verifier(null).valide());
    }

    @Test
    void seuls_le_proprietaire_et_l_administrateur_listent_les_certificats_d_un_evenement() {
        Utilisateur intrus = new Utilisateur();
        intrus.setId(99L);
        intrus.setRole(Role.ORGANISATEUR);
        Utilisateur admin = new Utilisateur();
        admin.setId(100L);
        admin.setRole(Role.ADMINISTRATEUR);
        Certificat c = certificat("EF-10-2-ABCDEF123456", sara);
        lenient().when(certificats.findByEvenementOrderByIdAsc(evenement)).thenReturn(List.of(c));

        assertEquals(1, service.certificatsEvenement(10L, organisateur).size());
        assertEquals(1, service.certificatsEvenement(10L, admin).size());
        assertThrows(ApiException.class, () -> service.certificatsEvenement(10L, intrus));
        assertThrows(ApiException.class, () -> service.certificatsEvenement(10L, sara));
    }

    @Test
    void l_eligibilite_distingue_les_certificats_delivres_et_restants() {
        Certificat deja = certificat("EF-10-2-ABCDEF123456", sara);
        lenient().when(certificats.findByEvenementOrderByIdAsc(evenement)).thenReturn(List.of(deja));

        EligibiliteCertificats e = service.eligibilite(10L, organisateur);

        assertTrue(e.evenementTermine());
        assertEquals(2, e.nbEligibles());
        assertEquals(1, e.nbCertificats());
        assertEquals(1, e.nbRestants());
        assertTrue(e.participants().get(0).certificatDelivre());
        assertEquals("EF-10-2-ABCDEF123456", e.participants().get(0).numero());
        assertFalse(e.participants().get(1).certificatDelivre());
        assertNull(e.participants().get(1).numero());
        assertThrows(ApiException.class, () -> service.eligibilite(10L, sara));
    }

    @Test
    void l_eligibilite_signale_un_evenement_non_termine() {
        evenement.setDateFin(LocalDateTime.now().plusHours(1));
        assertFalse(service.eligibilite(10L, organisateur).evenementTermine());
    }

    @Test
    void la_generation_automatique_ne_cree_que_pour_un_evenement_termine_et_non_annule() {
        assertEquals(2, service.genererAutomatiquement(10L));

        evenement.setDateFin(LocalDateTime.now().plusHours(1));
        assertEquals(0, service.genererAutomatiquement(10L));

        evenement.setDateFin(LocalDateTime.now().minusHours(1));
        evenement.setStatut(StatutEvenement.ANNULE);
        assertEquals(0, service.genererAutomatiquement(10L));

        assertEquals(0, service.genererAutomatiquement(404L));
        verify(certificats, times(2)).save(any(Certificat.class));
    }

    @Test
    void la_generation_automatique_ignore_les_certificats_deja_delivres() {
        lenient().when(certificats.findByParticipantAndEvenement(sara, evenement))
                .thenReturn(Optional.of(new Certificat()));
        lenient().when(certificats.findByParticipantAndEvenement(omar, evenement))
                .thenReturn(Optional.of(new Certificat()));

        assertEquals(0, service.genererAutomatiquement(10L));
        verify(certificats, never()).save(any(Certificat.class));
    }

    @Test
    void les_evenements_a_traiter_viennent_de_la_requete_dediee() {
        lenient().when(billets.evenementsTerminesAvecCertificatsManquants(eq(StatutBillet.UTILISE),
                eq(StatutReservation.CONFIRMEE), any(LocalDateTime.class), any(LocalDateTime.class)))
                .thenReturn(List.of(10L, 11L));

        assertEquals(List.of(10L, 11L), service.evenementsAGenerer(30));
    }
}
