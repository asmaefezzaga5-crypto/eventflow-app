package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Certificat;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.EligibiliteCertificats;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.CertificatRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.NotificationRepository;
import com.eventflow.repository.ReservationRepository;
import com.eventflow.repository.UtilisateurRepository;
import java.sql.Connection;
import java.sql.DriverManager;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

/**
 * Certificats sur une VRAIE base MySQL de test : eligibilite (billet utilise + reservation valide), evenement
 * termine, unicite sous generations simultanees. Meme garde-fou que les autres tests d'integration : la base doit se
 * terminer par "_test" ; si MySQL est injoignable le test est IGNORE. Les taches planifiees sont desactivees.
 */
@Tag("integration")
@SpringBootTest
class CertificatConcurrenceTest {

    private static final String URL = System.getenv().getOrDefault("TEST_DB_URL",
            "jdbc:mysql://localhost:3306/eventflow_test"
                    + "?createDatabaseIfNotExist=true&useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC");
    private static final String USER = System.getenv().getOrDefault("TEST_DB_USER", "root");
    private static final String PASSWORD = System.getenv().getOrDefault("TEST_DB_PASSWORD", "root123");

    static {
        String base = URL.substring(URL.lastIndexOf('/') + 1);
        if (base.contains("?")) {
            base = base.substring(0, base.indexOf('?'));
        }
        if (!base.endsWith("_test")) {
            throw new IllegalStateException("Refus : la base de test doit se terminer par _test (trouve : " + base + ")");
        }
    }

    @DynamicPropertySource
    static void baseDeTest(DynamicPropertyRegistry registre) {
        registre.add("spring.datasource.url", () -> URL);
        registre.add("spring.datasource.username", () -> USER);
        registre.add("spring.datasource.password", () -> PASSWORD);
        registre.add("spring.jpa.hibernate.ddl-auto", () -> "update");
        registre.add("eventflow.certificats.cron-generation", () -> "-");
        registre.add("eventflow.liste-attente.cron-expiration", () -> "-");
    }

    @BeforeAll
    static void mysqlDisponible() {
        boolean ok;
        try (Connection c = DriverManager.getConnection(URL, USER, PASSWORD)) {
            ok = c.isValid(3);
        } catch (Exception e) {
            ok = false;
        }
        assumeTrue(ok, "MySQL de test injoignable : test d'integration ignore");
    }

    @Autowired private CertificatService certificatService;
    @Autowired private GenerationCertificatsTask tache;
    @Autowired private CertificatRepository certificats;
    @Autowired private BilletRepository billets;
    @Autowired private ReservationRepository reservations;
    @Autowired private EvenementRepository evenements;
    @Autowired private UtilisateurRepository utilisateurs;
    @Autowired private NotificationRepository notifications;

    private final List<Long> idsEvenements = new ArrayList<>();
    private final List<Long> idsUtilisateurs = new ArrayList<>();

    @AfterEach
    void nettoyer() {
        for (Long id : idsEvenements) {
            evenements.findById(id).ifPresent(e -> {
                certificats.deleteAll(certificats.findByEvenementOrderByIdAsc(e));
                for (Reservation r : reservations.findByEvenementOrderByDateReservationAsc(e)) {
                    billets.deleteAll(billets.findByReservation(r));
                }
                reservations.deleteAll(reservations.findByEvenementOrderByDateReservationAsc(e));
            });
        }
        notifications.deleteAll(); // base de test dediee (garde-fou ci-dessus)
        evenements.deleteAllById(idsEvenements);
        utilisateurs.deleteAllById(idsUtilisateurs);
        idsEvenements.clear();
        idsUtilisateurs.clear();
    }

    @Test
    void seuls_les_participants_presents_avec_une_reservation_valide_obtiennent_un_certificat() {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        Utilisateur present = utilisateur("Sara El Amrani", Role.PARTICIPANT);
        Utilisateur absent = utilisateur("Omar Absent", Role.PARTICIPANT);
        Utilisateur annule = utilisateur("Lina Annulee", Role.PARTICIPANT);
        Evenement e = evenementTermine(orga);
        reservationAvecBillet(e, present, StatutReservation.CONFIRMEE, StatutBillet.UTILISE);
        reservationAvecBillet(e, absent, StatutReservation.CONFIRMEE, StatutBillet.VALIDE);
        reservationAvecBillet(e, annule, StatutReservation.ANNULEE, StatutBillet.UTILISE);

        List<Certificat> delivres = certificatService.genererPourEvenement(e.getId(), orga);

        assertEquals(1, delivres.size());
        assertEquals(present.getId(), delivres.get(0).getParticipant().getId());
        assertTrue(delivres.get(0).getNumero().matches("EF-\\d+-\\d+-[0-9A-F]{12}"));
        assertEquals("S. E. A.", certificatService.verifier(delivres.get(0).getNumero()).participantNom());

        EligibiliteCertificats eligibilite = certificatService.eligibilite(e.getId(), orga);
        assertTrue(eligibilite.evenementTermine());
        assertEquals(1, eligibilite.nbEligibles());
        assertEquals(0, eligibilite.nbRestants());
    }

    @Test
    void des_generations_simultanees_ne_creent_qu_un_certificat_par_participant() throws Exception {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        List<Utilisateur> presents = new ArrayList<>();
        Evenement e = evenementTermine(orga);
        for (int i = 0; i < 4; i++) {
            Utilisateur p = utilisateur("Participant " + i, Role.PARTICIPANT);
            presents.add(p);
            reservationAvecBillet(e, p, StatutReservation.CONFIRMEE, StatutBillet.UTILISE);
        }

        int threads = 8;
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        CountDownLatch depart = new CountDownLatch(1);
        List<Future<Integer>> futurs = new ArrayList<>();
        for (int i = 0; i < threads; i++) {
            final boolean automatique = i % 2 == 0; // melange generations manuelles et automatiques
            futurs.add(pool.submit(() -> {
                depart.await();
                return automatique
                        ? certificatService.genererAutomatiquement(e.getId())
                        : certificatService.genererPourEvenement(e.getId(), orga).size();
            }));
        }
        depart.countDown();
        for (Future<Integer> f : futurs) {
            f.get(60, TimeUnit.SECONDS); // aucune erreur technique (violation d'unicite) ne doit remonter
        }
        pool.shutdown();

        List<Certificat> en_base = certificats.findByEvenementOrderByIdAsc(evenements.findById(e.getId()).orElseThrow());
        assertEquals(4, en_base.size(), "exactement un certificat par participant present");
        assertEquals(4, en_base.stream().map(Certificat::getNumero).distinct().count(), "numeros uniques");
        assertEquals(4, en_base.stream().map(c -> c.getParticipant().getId()).distinct().count());
    }

    @Test
    void un_evenement_non_termine_ne_delivre_aucun_certificat() {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        Utilisateur p = utilisateur("Sara", Role.PARTICIPANT);
        Evenement e = evenementTermine(orga);
        e.setDateFin(LocalDateTime.now().plusHours(2));
        evenements.save(e);
        reservationAvecBillet(e, p, StatutReservation.CONFIRMEE, StatutBillet.UTILISE);

        assertThrows(ApiException.class, () -> certificatService.genererPourEvenement(e.getId(), orga));
        assertEquals(0, certificatService.genererAutomatiquement(e.getId()));
        assertTrue(certificats.findByEvenementOrderByIdAsc(evenements.findById(e.getId()).orElseThrow()).isEmpty());
        assertTrue(!certificatService.eligibilite(e.getId(), orga).evenementTermine());
    }

    @Test
    void la_tache_automatique_delivre_les_certificats_des_evenements_recemment_termines() {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        Utilisateur p = utilisateur("Sara", Role.PARTICIPANT);
        Evenement e = evenementTermine(orga);
        reservationAvecBillet(e, p, StatutReservation.CONFIRMEE, StatutBillet.UTILISE);
        assertTrue(certificatService.evenementsAGenerer(30).contains(e.getId()));

        tache.generer();

        List<Certificat> delivres = certificats.findByEvenementOrderByIdAsc(evenements.findById(e.getId()).orElseThrow());
        assertEquals(1, delivres.size());
        assertTrue(!certificatService.evenementsAGenerer(30).contains(e.getId()), "plus rien a generer ensuite");
    }

    @Test
    void un_autre_organisateur_ne_genere_ni_ne_liste_les_certificats() {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        Utilisateur intrus = utilisateur("Intrus", Role.ORGANISATEUR);
        Evenement e = evenementTermine(orga);

        assertThrows(ApiException.class, () -> certificatService.genererPourEvenement(e.getId(), intrus));
        assertThrows(ApiException.class, () -> certificatService.certificatsEvenement(e.getId(), intrus));
        assertThrows(ApiException.class, () -> certificatService.eligibilite(e.getId(), intrus));
    }

    // ------------------------------------------------------------------ outils (donnees reelles de la base _test)

    private Utilisateur utilisateur(String nom, Role role) {
        Utilisateur u = new Utilisateur();
        u.setNom(nom);
        u.setEmail(UUID.randomUUID() + "@test.local");
        u.setMotDePasseHash("hash-de-test");
        u.setRole(role);
        u = utilisateurs.save(u);
        idsUtilisateurs.add(u.getId());
        return u;
    }

    private Evenement evenementTermine(Utilisateur organisateur) {
        Evenement e = new Evenement();
        e.setTitre("Evenement de test");
        e.setDateDebut(LocalDateTime.now().minusHours(4));
        e.setDateFin(LocalDateTime.now().minusHours(1));
        e.setCapacite(50);
        e.setPlacesDisponibles(40);
        e.setPlacesNumerotees(false);
        e.setStatut(StatutEvenement.APPROUVE);
        e.setOrganisateur(organisateur);
        e = evenements.save(e);
        idsEvenements.add(e.getId());
        return e;
    }

    private void reservationAvecBillet(Evenement e, Utilisateur p, StatutReservation statutReservation,
                                       StatutBillet statutBillet) {
        Reservation r = new Reservation();
        r.setParticipant(p);
        r.setEvenement(evenements.findById(e.getId()).orElseThrow());
        r.setNombrePlaces(1);
        r.setStatut(statutReservation);
        r = reservations.save(r);
        Billet b = new Billet();
        b.setReservation(r);
        b.setCodeQR("TEST-" + UUID.randomUUID());
        b.setStatut(statutBillet);
        if (statutBillet == StatutBillet.UTILISE) {
            b.setDateValidation(LocalDateTime.now().minusHours(3));
        }
        billets.save(b);
    }
}
