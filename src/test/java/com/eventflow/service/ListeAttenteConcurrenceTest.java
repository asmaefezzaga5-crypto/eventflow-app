package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import com.eventflow.domain.Billet;
import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutAttente;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.Utilisateur;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EntreeListeAttenteRepository;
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
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutionException;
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
 * Liste d'attente sur une VRAIE base MySQL de test : retenue des places, confirmation, expiration, promotions
 * simultanees. Meme garde-fou que BilletConcurrenceTest : la base doit se terminer par "_test" (jamais la base de
 * developpement) ; si MySQL est injoignable le test est IGNORE. La tache planifiee est desactivee pour ne pas
 * interferer avec les donnees du test.
 */
@Tag("integration")
@SpringBootTest
class ListeAttenteConcurrenceTest {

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
        registre.add("eventflow.liste-attente.cron-expiration", () -> "-"); // tache planifiee desactivee
        registre.add("eventflow.liste-attente.delai-confirmation-minutes", () -> "60");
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

    @Autowired private ListeAttenteService listeAttente;
    @Autowired private ExpirationListeAttenteTask tache;
    @Autowired private ReservationService reservationService;
    @Autowired private EntreeListeAttenteRepository attente;
    @Autowired private EvenementRepository evenements;
    @Autowired private UtilisateurRepository utilisateurs;
    @Autowired private ReservationRepository reservations;
    @Autowired private BilletRepository billets;
    @Autowired private NotificationRepository notifications;

    private final List<Long> idsEvenements = new ArrayList<>();
    private final List<Long> idsUtilisateurs = new ArrayList<>();

    @AfterEach
    void nettoyer() {
        for (Long id : idsEvenements) {
            evenements.findById(id).ifPresent(e -> {
                attente.deleteAll(attente.findByEvenementOrderByIdAsc(e));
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

    // ------------------------------------------------------------------ scenarios

    @Test
    void parcours_complet_places_retenues_puis_confirmation_refus_et_reservation_directe() {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        Utilisateur p0 = utilisateur("P0", Role.PARTICIPANT);
        Utilisateur p1 = utilisateur("P1", Role.PARTICIPANT);
        Utilisateur p2 = utilisateur("P2", Role.PARTICIPANT);
        Utilisateur p3 = utilisateur("P3", Role.PARTICIPANT);
        Evenement e = evenement(orga, 2, 2);

        Reservation r0 = reservationService.reserver(e.getId(), 2, p0);
        assertEquals(0, places(e));
        listeAttente.rejoindre(e.getId(), 1, p1);
        listeAttente.rejoindre(e.getId(), 1, p2);

        // l'annulation libere 2 places : les deux demandes sont proposees et leurs places retenues
        reservationService.annuler(r0.getId(), p0);
        assertEquals(StatutAttente.PROPOSEE, statut(e, p1));
        assertEquals(StatutAttente.PROPOSEE, statut(e, p2));
        assertEquals(0, places(e), "les places proposees sont retenues");
        assertThrows(ApiException.class, () -> reservationService.reserver(e.getId(), 1, p3),
                "une reservation directe ne peut pas prendre une place retenue");

        Reservation r1 = listeAttente.confirmer(e.getId(), p1);
        assertEquals(StatutReservation.CONFIRMEE, reservations.findById(r1.getId()).orElseThrow().getStatut());
        assertEquals(StatutAttente.CONFIRMEE, statut(e, p1));
        assertEquals(0, places(e));

        assertTrue(listeAttente.quitter(e.getId(), p2)); // refus de la place proposee
        assertEquals(StatutAttente.ANNULEE, statut(e, p2));
        assertEquals(1, places(e), "la place refusee est rendue");

        reservationService.reserver(e.getId(), 1, p3);
        assertEquals(0, places(e));
        assertEquals(3, attente.findByEvenementOrderByIdAsc(evenements.findById(e.getId()).orElseThrow()).size() + 1,
                "l'historique est conserve : deux demandes (confirmee, annulee) restent en base");
    }

    @Test
    void plusieurs_confirmations_simultanees_ne_creent_qu_une_seule_reservation() throws Exception {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        Utilisateur p0 = utilisateur("P0", Role.PARTICIPANT);
        Utilisateur p1 = utilisateur("P1", Role.PARTICIPANT);
        Evenement e = evenement(orga, 1, 1);
        Reservation r0 = reservationService.reserver(e.getId(), 1, p0);
        listeAttente.rejoindre(e.getId(), 1, p1);
        reservationService.annuler(r0.getId(), p0);
        assertEquals(StatutAttente.PROPOSEE, statut(e, p1));

        List<Object> resultats = simultanes(8, () -> listeAttente.confirmer(e.getId(), p1));

        long succes = resultats.stream().filter(r -> r instanceof Reservation).count();
        assertEquals(1, succes, "une seule confirmation doit aboutir");
        assertEquals(7, resultats.stream().filter(r -> r instanceof ApiException).count());
        Evenement rechargé = evenements.findById(e.getId()).orElseThrow();
        long confirmees = reservations.findByEvenementOrderByDateReservationAsc(rechargé).stream()
                .filter(r -> r.getStatut() == StatutReservation.CONFIRMEE && r.getParticipant().getId().equals(p1.getId()))
                .count();
        assertEquals(1, confirmees);
        assertEquals(0, rechargé.getPlacesDisponibles());
        assertEquals(StatutAttente.CONFIRMEE, statut(e, p1));
    }

    @Test
    void des_promotions_simultanees_ne_proposent_la_place_qu_a_un_seul_participant() throws Exception {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        Utilisateur p1 = utilisateur("P1", Role.PARTICIPANT);
        Utilisateur p2 = utilisateur("P2", Role.PARTICIPANT);
        Evenement e = evenement(orga, 1, 1); // une place libre
        demandeDirecte(e, p1, 1);
        demandeDirecte(e, p2, 1);

        List<Object> resultats = simultanes(8, () -> listeAttente.promouvoir(e.getId()));

        int promus = resultats.stream().mapToInt(r -> (Integer) r).sum();
        assertEquals(1, promus, "une seule place : un seul participant propose");
        assertEquals(StatutAttente.PROPOSEE, statut(e, p1), "l'ordre d'inscription est respecte");
        assertEquals(StatutAttente.EN_ATTENTE, statut(e, p2));
        assertEquals(0, places(e));
    }

    @Test
    void la_confirmation_apres_l_echeance_echoue_et_l_expiration_propose_au_suivant() throws Exception {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        Utilisateur p1 = utilisateur("P1", Role.PARTICIPANT);
        Utilisateur p2 = utilisateur("P2", Role.PARTICIPANT);
        Evenement e = evenement(orga, 1, 0); // place retenue pour p1
        EntreeListeAttente proposee = demandeDirecte(e, p1, 1);
        proposee.setStatut(StatutAttente.PROPOSEE);
        proposee.setDateProposition(LocalDateTime.now().minusMinutes(65));
        proposee.setDateLimiteConfirmation(LocalDateTime.now().minusMinutes(5));
        attente.save(proposee);
        demandeDirecte(e, p2, 1);

        // confirmation et expiration en meme temps : dans tous les cas, p1 n'obtient pas la place
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch depart = new CountDownLatch(1);
        Future<?> confirmation = pool.submit(() -> {
            depart.await();
            assertThrows(ApiException.class, () -> listeAttente.confirmer(e.getId(), p1));
            return null;
        });
        Future<Integer> expiration = pool.submit(() -> {
            depart.await();
            return listeAttente.expirerPourEvenement(e.getId());
        });
        depart.countDown();
        confirmation.get(30, TimeUnit.SECONDS);
        assertTrue(expiration.get(30, TimeUnit.SECONDS) <= 1);
        pool.shutdown();

        // si la confirmation a ete traitee avant l'expiration, l'expiration a eu lieu ensuite : etat final identique
        listeAttente.expirerPourEvenement(e.getId());
        assertEquals(StatutAttente.EXPIREE, statut(e, p1));
        assertEquals(StatutAttente.PROPOSEE, statut(e, p2), "la place expiree est proposee au suivant");
        assertEquals(0, places(e), "la place est retenue pour p2");
        assertTrue(reservations.findByEvenementOrderByDateReservationAsc(
                evenements.findById(e.getId()).orElseThrow()).isEmpty());
    }

    @Test
    void la_tache_planifiee_expire_les_propositions_echues() {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        Utilisateur p1 = utilisateur("P1", Role.PARTICIPANT);
        Evenement e = evenement(orga, 1, 0);
        EntreeListeAttente proposee = demandeDirecte(e, p1, 1);
        proposee.setStatut(StatutAttente.PROPOSEE);
        proposee.setDateLimiteConfirmation(LocalDateTime.now().minusMinutes(1));
        attente.save(proposee);

        tache.expirer();

        assertEquals(StatutAttente.EXPIREE, statut(e, p1));
        assertNotNull(attente.findById(proposee.getId()).orElseThrow().getDateCloture());
        assertEquals(1, places(e), "personne en attente : la place redevient disponible");
    }

    @Test
    void la_promotion_manuelle_suit_les_memes_regles_que_l_automatique() {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        Utilisateur autre = utilisateur("Autre", Role.ORGANISATEUR);
        Utilisateur p1 = utilisateur("P1", Role.PARTICIPANT);
        Evenement e = evenement(orga, 2, 1);
        demandeDirecte(e, p1, 2);

        assertThrows(ApiException.class, () -> listeAttente.promouvoirSuivant(e.getId(), orga),
                "la demande de 2 places ne tient pas dans 1 place disponible");
        assertThrows(ApiException.class, () -> listeAttente.promouvoirSuivant(e.getId(), autre),
                "seul le proprietaire peut promouvoir");
        assertEquals(StatutAttente.EN_ATTENTE, statut(e, p1));

        Evenement ev = evenements.findById(e.getId()).orElseThrow();
        ev.setPlacesDisponibles(2);
        evenements.save(ev);

        assertEquals(StatutAttente.PROPOSEE, listeAttente.promouvoirSuivant(e.getId(), orga).statut());
        assertEquals(0, places(e));
    }

    @Test
    void on_ne_rejoint_pas_deux_fois_et_l_historique_permet_de_revenir() {
        Utilisateur orga = utilisateur("Orga", Role.ORGANISATEUR);
        Utilisateur p0 = utilisateur("P0", Role.PARTICIPANT);
        Utilisateur p1 = utilisateur("P1", Role.PARTICIPANT);
        Evenement e = evenement(orga, 1, 1);
        reservationService.reserver(e.getId(), 1, p0);

        listeAttente.rejoindre(e.getId(), 1, p1);
        assertThrows(ApiException.class, () -> listeAttente.rejoindre(e.getId(), 1, p1));

        listeAttente.quitter(e.getId(), p1);
        listeAttente.rejoindre(e.getId(), 1, p1); // possible apres avoir quitte : nouvelle demande, nouveau rang
        List<EntreeListeAttente> toutes = attente.findByEvenementOrderByIdAsc(evenements.findById(e.getId()).orElseThrow());
        assertEquals(2, toutes.size());
        assertEquals(StatutAttente.ANNULEE, toutes.get(0).getStatut());
        assertEquals(StatutAttente.EN_ATTENTE, toutes.get(1).getStatut());
        assertEquals(1, listeAttente.rang(toutes.get(1)));
    }

    // ------------------------------------------------------------------ outils (donnees reelles de la base _test)

    private List<Object> simultanes(int threads, Callable<Object> tache) throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(threads);
        CountDownLatch depart = new CountDownLatch(1);
        List<Future<Object>> futurs = new ArrayList<>();
        for (int i = 0; i < threads; i++) {
            futurs.add(pool.submit(() -> {
                depart.await();
                return tache.call();
            }));
        }
        depart.countDown();
        List<Object> resultats = new ArrayList<>();
        for (Future<Object> f : futurs) {
            try {
                resultats.add(f.get(60, TimeUnit.SECONDS));
            } catch (ExecutionException e) {
                resultats.add(e.getCause());
            }
        }
        pool.shutdown();
        return resultats;
    }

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

    private Evenement evenement(Utilisateur organisateur, int capacite, int placesDisponibles) {
        Evenement e = new Evenement();
        e.setTitre("Evenement de test");
        e.setDateDebut(LocalDateTime.now().plusDays(2));
        e.setDateFin(LocalDateTime.now().plusDays(2).plusHours(3));
        e.setCapacite(capacite);
        e.setPlacesDisponibles(placesDisponibles);
        e.setPlacesNumerotees(false);
        e.setStatut(StatutEvenement.APPROUVE);
        e.setOrganisateur(organisateur);
        e = evenements.save(e);
        idsEvenements.add(e.getId());
        return e;
    }

    /** Demande creee directement en base (sans passer par rejoindre, qui refuse si des places sont libres). */
    private EntreeListeAttente demandeDirecte(Evenement e, Utilisateur p, int places) {
        EntreeListeAttente a = new EntreeListeAttente();
        a.setEvenement(evenements.findById(e.getId()).orElseThrow());
        a.setParticipant(p);
        a.setNombrePlaces(places);
        return attente.save(a);
    }

    private int places(Evenement e) {
        return evenements.findById(e.getId()).orElseThrow().getPlacesDisponibles();
    }

    private StatutAttente statut(Evenement e, Utilisateur p) {
        List<EntreeListeAttente> demandes = attente.findByEvenementOrderByIdAsc(evenements.findById(e.getId()).orElseThrow());
        for (int i = demandes.size() - 1; i >= 0; i--) {
            if (demandes.get(i).getParticipant().getId().equals(p.getId())) {
                return demandes.get(i).getStatut();
            }
        }
        throw new IllegalStateException("aucune demande pour " + p.getNom());
    }
}
