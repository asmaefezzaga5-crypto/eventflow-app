package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import com.eventflow.domain.Billet;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.ResultatScan;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.ResultatValidation;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EvenementRepository;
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
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

/**
 * Test d'integration de la validation des billets sur une VRAIE base MySQL.
 *
 * <p>Securite : ce test n'utilise JAMAIS la base de developpement. L'URL est imposee par
 * {@link DynamicPropertySource} (priorite sur application.yml et sur les variables d'environnement
 * Spring) et le nom de la base doit se terminer par "_test", sinon le test echoue immediatement
 * avant tout acces. Si MySQL est injoignable, le test est IGNORE (et non reussi).
 *
 * <p>Variables optionnelles : TEST_DB_URL, TEST_DB_USER, TEST_DB_PASSWORD.
 */
@Tag("integration")
@SpringBootTest
class BilletConcurrenceTest {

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
    }

    @BeforeAll
    static void mysqlDisponible() {
        boolean ok;
        try (Connection c = DriverManager.getConnection(URL, USER, PASSWORD)) {
            ok = c.isValid(3);
        } catch (Exception e) {
            ok = false;
        }
        assumeTrue(ok, "MySQL de test injoignable : test d'integration ignore (voir la procedure de preparation)");
    }

    @Autowired private BilletService service;
    @Autowired private QrCodeService qr;
    @Autowired private BilletRepository billets;
    @Autowired private ReservationRepository reservations;
    @Autowired private EvenementRepository evenements;
    @Autowired private UtilisateurRepository utilisateurs;

    private final List<Long> idsBillets = new ArrayList<>();
    private final List<Long> idsReservations = new ArrayList<>();
    private final List<Long> idsEvenements = new ArrayList<>();
    private final List<Long> idsUtilisateurs = new ArrayList<>();

    private Utilisateur organisateur;
    private Utilisateur participant;
    private Evenement evenement;

    @BeforeEach
    void preparer() {
        organisateur = utilisateur("Orga", Role.ORGANISATEUR);
        participant = utilisateur("Sara", Role.PARTICIPANT);
        evenement = evenement(LocalDateTime.now().plusHours(3));
    }

    @AfterEach
    void nettoyer() {
        billets.deleteAllById(idsBillets);
        reservations.deleteAllById(idsReservations);
        evenements.deleteAllById(idsEvenements);
        utilisateurs.deleteAllById(idsUtilisateurs);
        idsBillets.clear();
        idsReservations.clear();
        idsEvenements.clear();
        idsUtilisateurs.clear();
    }

    @Test
    void plusieurs_scans_simultanes_n_acceptent_le_billet_qu_une_seule_fois() throws Exception {
        final int threads = 8;
        for (int tour = 0; tour < 5; tour++) {
            Billet billet = billet(evenement);
            String code = billet.getCodeQR();

            ExecutorService pool = Executors.newFixedThreadPool(threads);
            CountDownLatch depart = new CountDownLatch(1);
            List<Future<ResultatValidation>> futurs = new ArrayList<>();
            for (int i = 0; i < threads; i++) {
                futurs.add(pool.submit(() -> {
                    depart.await();
                    return service.valider(code, evenement.getId(), organisateur);
                }));
            }
            depart.countDown();

            int acceptes = 0;
            int dejaUtilises = 0;
            for (Future<ResultatValidation> f : futurs) {
                ResultatValidation r = f.get(30, TimeUnit.SECONDS);
                if (r.accepte()) {
                    acceptes++;
                } else if (r.resultat() == ResultatScan.DEJA_UTILISE) {
                    dejaUtilises++;
                }
            }
            pool.shutdown();

            assertEquals(1, acceptes, "tour " + tour + " : un seul scan doit etre accepte");
            assertEquals(threads - 1, dejaUtilises, "tour " + tour + " : les autres doivent etre DEJA_UTILISE");
            Billet recharge = billets.findById(billet.getId()).orElseThrow();
            assertEquals(StatutBillet.UTILISE, recharge.getStatut());
            assertNotNull(recharge.getDateValidation());
        }
    }

    @Test
    void parcours_reel_valide_puis_deuxieme_scan_refuse() {
        Billet billet = billet(evenement);

        ResultatValidation premier = service.valider(billet.getCodeQR(), evenement.getId(), organisateur);
        ResultatValidation second = service.valider(billet.getCodeQR(), evenement.getId(), organisateur);

        assertTrue(premier.accepte());
        assertEquals(ResultatScan.VALIDE, premier.resultat());
        assertEquals(ResultatScan.DEJA_UTILISE, second.resultat());
        assertEquals(StatutBillet.UTILISE, billets.findById(billet.getId()).orElseThrow().getStatut());
    }

    @Test
    void un_autre_organisateur_est_refuse_et_le_billet_reste_valide() {
        Billet billet = billet(evenement);
        Utilisateur intrus = utilisateur("Intrus", Role.ORGANISATEUR);

        ResultatValidation r = service.valider(billet.getCodeQR(), evenement.getId(), intrus);

        assertEquals(ResultatScan.EVENEMENT_NON_AUTORISE, r.resultat());
        assertEquals(StatutBillet.VALIDE, billets.findById(billet.getId()).orElseThrow().getStatut());
    }

    @Test
    void un_billet_annule_en_base_est_refuse() {
        Billet billet = billet(evenement);
        billet.setStatut(StatutBillet.ANNULE);
        billets.save(billet);

        ResultatValidation r = service.valider(billet.getCodeQR(), evenement.getId(), organisateur);

        assertEquals(ResultatScan.ANNULE, r.resultat());
    }

    @Test
    void un_evenement_termine_fait_expirer_le_billet_en_base() {
        Evenement fini = evenement(LocalDateTime.now().minusMinutes(10));
        Billet billet = billet(fini);

        ResultatValidation r = service.valider(billet.getCodeQR(), fini.getId(), organisateur);

        assertEquals(ResultatScan.EVENEMENT_TERMINE, r.resultat());
        assertEquals(StatutBillet.EXPIRE, billets.findById(billet.getId()).orElseThrow().getStatut());
    }

    @Test
    void un_code_falsifie_est_invalide() {
        String code = billet(evenement).getCodeQR();
        char dernier = code.charAt(code.length() - 1);
        String falsifie = code.substring(0, code.length() - 1) + (dernier == 'A' ? 'B' : 'A');

        assertEquals(ResultatScan.INVALIDE,
                service.valider(falsifie, evenement.getId(), organisateur).resultat());
    }

    @Test
    void un_participant_ne_peut_pas_valider() {
        Billet billet = billet(evenement);
        assertThrows(RuntimeException.class,
                () -> service.valider(billet.getCodeQR(), evenement.getId(), participant));
    }

    // ---- Donnees de test reelles, creees puis supprimees dans la base _test ----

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

    private Evenement evenement(LocalDateTime fin) {
        Evenement e = new Evenement();
        e.setTitre("Evenement de test");
        e.setDateDebut(fin.minusHours(2));
        e.setDateFin(fin);
        e.setCapacite(50);
        e.setPlacesDisponibles(49);
        e.setPlacesNumerotees(false);
        e.setStatut(StatutEvenement.APPROUVE);
        e.setOrganisateur(organisateur);
        e = evenements.save(e);
        idsEvenements.add(e.getId());
        return e;
    }

    private Billet billet(Evenement e) {
        Reservation r = new Reservation();
        r.setParticipant(participant);
        r.setEvenement(e);
        r.setNombrePlaces(1);
        r = reservations.save(r);
        idsReservations.add(r.getId());
        Billet b = new Billet();
        b.setReservation(r);
        b.setCodeQR(qr.generer());
        b = billets.save(b);
        idsBillets.add(b.getId());
        return b;
    }
}
