package com.eventflow.service;

import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutAttente;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.DemandeAttente;
import com.eventflow.dto.SituationAttente;
import com.eventflow.event.PlacesLibereesEvent;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.EntreeListeAttenteRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * Liste d'attente d'un evenement complet (BF-16), avec proposition, confirmation et expiration.
 *
 * <p>Regles :
 * <ol>
 *   <li>Toute operation qui modifie les places ou une demande prend le verrou pessimiste de l'evenement.</li>
 *   <li>Quand des places se liberent, la premiere demande EN_ATTENTE (ordre strict d'inscription) dont le
 *       nombre de places tient dans les places disponibles passe a PROPOSEE : ses places sont deduites tout de
 *       suite de {@code placesDisponibles} (retenues), donc personne d'autre ne peut les reserver.</li>
 *   <li>Le participant confirme avant l'echeance : les places retenues sont rendues puis la reservation est
 *       creee dans la meme transaction. Sinon la proposition expire (tache planifiee), les places sont rendues
 *       et la demande suivante est proposee.</li>
 *   <li>Un delai de 0 minute conserve l'attribution immediate d'origine.</li>
 *   <li>Les demandes ne sont jamais supprimees ; une seule demande ouverte (EN_ATTENTE ou PROPOSEE) existe par
 *       participant et par evenement.</li>
 *   <li>La promotion automatique et la promotion manuelle de l'organisateur passent par la meme methode.</li>
 * </ol>
 */
@Service
public class ListeAttenteService {

    private static final int PROMOTIONS_MAX_PAR_PASSAGE = 100;
    private static final List<StatutAttente> OUVERTES = List.of(StatutAttente.EN_ATTENTE, StatutAttente.PROPOSEE);
    private static final DateTimeFormatter FORMAT_DATE = DateTimeFormatter.ofPattern("dd/MM/yyyy 'a' HH:mm");

    private final EntreeListeAttenteRepository attente;
    private final EvenementRepository evenements;
    private final ReservationRepository reservations;
    private final ReservationService reservationService;
    private final NotificationService notifications;
    private final int delaiConfirmationMinutes;

    public ListeAttenteService(EntreeListeAttenteRepository attente, EvenementRepository evenements,
                               ReservationRepository reservations, ReservationService reservationService,
                               NotificationService notifications,
                               @Value("${eventflow.liste-attente.delai-confirmation-minutes:60}")
                               int delaiConfirmationMinutes) {
        this.attente = attente;
        this.evenements = evenements;
        this.reservations = reservations;
        this.reservationService = reservationService;
        this.notifications = notifications;
        this.delaiConfirmationMinutes = delaiConfirmationMinutes;
    }

    // ---------------------------------------------------------------- participant

    @Transactional
    public EntreeListeAttente rejoindre(Long evenementId, int nombrePlaces, Utilisateur participant) {
        if (nombrePlaces < 1 || nombrePlaces > ReservationService.PLACES_MAX_PAR_RESERVATION) {
            throw ApiException.demandeInvalide("Le nombre de places doit etre compris entre 1 et "
                    + ReservationService.PLACES_MAX_PAR_RESERVATION);
        }
        Evenement evenement = evenements.findByIdForUpdate(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        if (!ouvertAuxPromotions(evenement)) {
            throw ApiException.demandeInvalide("Cet evenement n'accepte plus d'inscriptions");
        }
        if (evenement.getPlacesDisponibles() >= nombrePlaces) {
            throw ApiException.demandeInvalide("Des places sont disponibles : reservez directement");
        }
        if (reservations.existsByParticipantAndEvenementAndStatut(participant, evenement,
                StatutReservation.CONFIRMEE)) {
            throw ApiException.demandeInvalide("Vous avez deja une reservation confirmee pour cet evenement");
        }
        if (attente.existsByParticipantAndEvenementAndStatutIn(participant, evenement, OUVERTES)) {
            throw ApiException.demandeInvalide("Vous etes deja sur la liste d'attente de cet evenement");
        }

        EntreeListeAttente entree = new EntreeListeAttente();
        entree.setParticipant(participant);
        entree.setEvenement(evenement);
        entree.setNombrePlaces(nombrePlaces);
        entree = attente.save(entree);

        notifications.notifier(participant, TypeNotification.CONFIRMATION, "Liste d'attente",
                "Vous etes en position " + rang(entree) + " sur la liste d'attente de « "
                        + evenement.getTitre() + " ».");
        return entree;
    }

    /** Quitte la liste (ou refuse une place proposee) : la demande passe a ANNULEE et reste dans l'historique. */
    @Transactional
    public boolean quitter(Long evenementId, Utilisateur participant) {
        Evenement evenement = evenements.findByIdForUpdate(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        EntreeListeAttente entree = attente
                .findFirstByParticipantAndEvenementAndStatutInOrderByIdDesc(participant, evenement, OUVERTES)
                .orElseThrow(() -> ApiException.introuvable("Vous n'etes pas sur la liste d'attente"));
        boolean placesRetenues = entree.getStatut() == StatutAttente.PROPOSEE;
        if (placesRetenues) {
            rendrePlaces(evenement, entree);
            evenements.save(evenement);
        }
        cloturer(entree, StatutAttente.ANNULEE, LocalDateTime.now());
        if (placesRetenues && ouvertAuxPromotions(evenement)) {
            promouvoirSousVerrou(evenement, PROMOTIONS_MAX_PAR_PASSAGE);
        }
        return true;
    }

    /** Confirme la place proposee : les places retenues sont rendues puis reservees, dans la meme transaction. */
    @Transactional
    public Reservation confirmer(Long evenementId, Utilisateur participant) {
        Evenement evenement = evenements.findByIdForUpdate(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        EntreeListeAttente entree = attente
                .findFirstByParticipantAndEvenementAndStatutInOrderByIdDesc(participant, evenement,
                        List.of(StatutAttente.PROPOSEE))
                .orElseThrow(() -> ApiException.demandeInvalide(
                        "Aucune place ne vous est proposee pour cet evenement"));
        LocalDateTime maintenant = LocalDateTime.now();
        if (entree.getDateLimiteConfirmation() == null || entree.getDateLimiteConfirmation().isBefore(maintenant)) {
            // l'expiration (tache planifiee) rendra les places et proposera la place au suivant
            throw ApiException.demandeInvalide("Le delai de confirmation est depasse");
        }
        if (!ouvertAuxPromotions(evenement)) {
            throw ApiException.demandeInvalide("Cet evenement n'accepte plus de reservations");
        }
        if (reservations.existsByParticipantAndEvenementAndStatut(participant, evenement,
                StatutReservation.CONFIRMEE)) {
            throw ApiException.demandeInvalide("Vous avez deja une reservation confirmee pour cet evenement");
        }

        rendrePlaces(evenement, entree);
        Reservation reservation = reservationService.creerReservationConfirmee(
                evenement, entree.getNombrePlaces(), participant);
        entree.setReservation(reservation);
        cloturer(entree, StatutAttente.CONFIRMEE, maintenant);

        notifications.notifier(participant, TypeNotification.CONFIRMATION, "Reservation confirmee",
                "Votre reservation de " + entree.getNombrePlaces() + " place(s) pour « " + evenement.getTitre()
                        + " » est confirmee, vos billets sont disponibles.");
        return reservation;
    }

    /** Toutes les demandes du participant, avec leur statut (historique compris), les plus recentes d'abord. */
    @Transactional(readOnly = true)
    public List<EntreeListeAttente> mesAttentes(Utilisateur participant) {
        return attente.findByParticipantOrderByDateInscriptionDesc(participant);
    }

    /** Rang dans la file : 1 pour le premier inscrit ; 0 si la demande n'est plus EN_ATTENTE. */
    @Transactional(readOnly = true)
    public int rang(EntreeListeAttente entree) {
        if (entree.getStatut() != StatutAttente.EN_ATTENTE) {
            return 0;
        }
        return (int) attente.countByEvenementAndStatutAndIdLessThan(
                entree.getEvenement(), StatutAttente.EN_ATTENTE, entree.getId()) + 1;
    }

    // ---------------------------------------------------------------- organisateur

    @Transactional(readOnly = true)
    public SituationAttente situation(Long evenementId, Utilisateur organisateur) {
        Evenement evenement = evenements.findById(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        verifierProprietaire(evenement, organisateur);

        List<DemandeAttente> demandes = new ArrayList<>();
        int rang = 0;
        for (EntreeListeAttente e : attente.findByEvenementOrderByIdAsc(evenement)) {
            demandes.add(versDemande(e, e.getStatut() == StatutAttente.EN_ATTENTE ? ++rang : 0));
        }
        return new SituationAttente(
                evenement.getPlacesDisponibles(),
                (int) attente.sommePlaces(evenement, StatutAttente.PROPOSEE),
                (int) attente.countByEvenementAndStatut(evenement, StatutAttente.EN_ATTENTE),
                (int) attente.countByEvenementAndStatut(evenement, StatutAttente.PROPOSEE),
                delaiConfirmationMinutes,
                demandes);
    }

    /** Promotion manuelle du prochain participant : memes regles que la promotion automatique. */
    @Transactional
    public DemandeAttente promouvoirSuivant(Long evenementId, Utilisateur organisateur) {
        Evenement evenement = evenements.findByIdForUpdate(evenementId)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));
        verifierProprietaire(evenement, organisateur);
        if (!ouvertAuxPromotions(evenement)) {
            throw ApiException.demandeInvalide("Cet evenement n'accepte plus de promotions");
        }
        List<EntreeListeAttente> promus = promouvoirSousVerrou(evenement, 1);
        if (promus.isEmpty()) {
            Optional<EntreeListeAttente> tete = attente
                    .findFirstByEvenementAndStatutOrderByIdAsc(evenement, StatutAttente.EN_ATTENTE);
            throw ApiException.demandeInvalide(tete.isEmpty()
                    ? "Aucune demande en attente"
                    : "Le prochain participant demande " + tete.get().getNombrePlaces()
                            + " place(s) mais seulement " + evenement.getPlacesDisponibles()
                            + " sont disponibles");
        }
        return versDemande(promus.get(0), 0);
    }

    // ---------------------------------------------------------------- automatisation

    /** Appelee apres chaque liberation de places, dans une nouvelle transaction. */
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void surPlacesLiberees(PlacesLibereesEvent evenement) {
        promouvoir(evenement.evenementId());
    }

    /**
     * Promotion automatique des premieres demandes tant qu'elles tiennent dans les places disponibles.
     * L'ordre d'arrivee est strict : si la premiere demande veut plus de places qu'il n'y en a, la file attend.
     */
    @Transactional
    public int promouvoir(Long evenementId) {
        Optional<Evenement> trouve = evenements.findByIdForUpdate(evenementId);
        if (trouve.isEmpty() || !ouvertAuxPromotions(trouve.get())) {
            return 0;
        }
        return promouvoirSousVerrou(trouve.get(), PROMOTIONS_MAX_PAR_PASSAGE).size();
    }

    /** Evenements ayant au moins une proposition dont l'echeance est passee. */
    @Transactional(readOnly = true)
    public List<Long> evenementsAvecPropositionsExpirees() {
        return attente.evenementIdsAvecPropositionsExpirees(StatutAttente.PROPOSEE, LocalDateTime.now());
    }

    /** Expire les propositions echues d'un evenement, rend les places, puis propose au suivant. */
    @Transactional
    public int expirerPourEvenement(Long evenementId) {
        Optional<Evenement> trouve = evenements.findByIdForUpdate(evenementId);
        if (trouve.isEmpty()) {
            return 0;
        }
        Evenement evenement = trouve.get();
        LocalDateTime maintenant = LocalDateTime.now();
        List<EntreeListeAttente> expirees = attente.findByEvenementAndStatutAndDateLimiteConfirmationBefore(
                evenement, StatutAttente.PROPOSEE, maintenant);
        for (EntreeListeAttente entree : expirees) {
            rendrePlaces(evenement, entree);
            cloturer(entree, StatutAttente.EXPIREE, maintenant);
            notifications.notifier(entree.getParticipant(), TypeNotification.CONFIRMATION, "Proposition expiree",
                    "Le delai de confirmation est depasse : la place proposee pour « " + evenement.getTitre()
                            + " » a ete remise a la liste d'attente.");
        }
        if (!expirees.isEmpty()) {
            evenements.save(evenement);
            if (ouvertAuxPromotions(evenement)) {
                promouvoirSousVerrou(evenement, PROMOTIONS_MAX_PAR_PASSAGE);
            }
        }
        return expirees.size();
    }

    // ---------------------------------------------------------------- coeur commun (verrou deja pris)

    /**
     * Seul point de promotion, utilise par l'automatique et le manuel. Les demandes dont le participant a deja une
     * reservation confirmee sont closes (ANNULEE) sans consommer de place. Retourne les demandes promues.
     */
    private List<EntreeListeAttente> promouvoirSousVerrou(Evenement evenement, int max) {
        List<EntreeListeAttente> promus = new ArrayList<>();
        for (int tour = 0; tour < 2 * PROMOTIONS_MAX_PAR_PASSAGE && promus.size() < max; tour++) {
            Optional<EntreeListeAttente> tete = attente
                    .findFirstByEvenementAndStatutOrderByIdAsc(evenement, StatutAttente.EN_ATTENTE);
            if (tete.isEmpty()) {
                break;
            }
            EntreeListeAttente entree = tete.get();
            if (reservations.existsByParticipantAndEvenementAndStatut(entree.getParticipant(), evenement,
                    StatutReservation.CONFIRMEE)) {
                cloturer(entree, StatutAttente.ANNULEE, LocalDateTime.now());
                continue;
            }
            if (entree.getNombrePlaces() > evenement.getPlacesDisponibles()) {
                break;
            }
            if (delaiConfirmationMinutes <= 0) {
                attribuer(evenement, entree);
            } else {
                proposer(evenement, entree);
            }
            promus.add(entree);
        }
        return promus;
    }

    /** Retient les places et fixe l'echeance de confirmation. */
    private void proposer(Evenement evenement, EntreeListeAttente entree) {
        evenement.setPlacesDisponibles(evenement.getPlacesDisponibles() - entree.getNombrePlaces());
        evenements.save(evenement);
        LocalDateTime maintenant = LocalDateTime.now();
        entree.setStatut(StatutAttente.PROPOSEE);
        entree.setDateProposition(maintenant);
        entree.setDateLimiteConfirmation(maintenant.plusMinutes(delaiConfirmationMinutes));
        attente.save(entree);
        notifications.notifier(entree.getParticipant(), TypeNotification.PLACE_LIBEREE, "Une place s'est liberee",
                "Une place est reservee pour vous (" + entree.getNombrePlaces() + " place(s)) pour « "
                        + evenement.getTitre() + " ». Confirmez avant le "
                        + FORMAT_DATE.format(entree.getDateLimiteConfirmation())
                        + ", sinon elle sera proposee au participant suivant.");
    }

    /** Delai nul : reservation creee immediatement (comportement d'origine). */
    private void attribuer(Evenement evenement, EntreeListeAttente entree) {
        Reservation reservation = reservationService.creerReservationConfirmee(
                evenement, entree.getNombrePlaces(), entree.getParticipant());
        entree.setReservation(reservation);
        cloturer(entree, StatutAttente.CONFIRMEE, LocalDateTime.now());
        notifications.notifier(entree.getParticipant(), TypeNotification.PLACE_LIBEREE, "Une place s'est liberee",
                "Votre reservation de " + entree.getNombrePlaces() + " place(s) pour « "
                        + evenement.getTitre() + " » est confirmee, vos billets sont disponibles.");
    }

    private void rendrePlaces(Evenement evenement, EntreeListeAttente entree) {
        evenement.setPlacesDisponibles(Math.min(evenement.getCapacite(),
                evenement.getPlacesDisponibles() + entree.getNombrePlaces()));
    }

    private void cloturer(EntreeListeAttente entree, StatutAttente statut, LocalDateTime maintenant) {
        entree.setStatut(statut);
        entree.setDateCloture(maintenant);
        attente.save(entree);
    }

    private boolean ouvertAuxPromotions(Evenement evenement) {
        return evenement.getStatut() == StatutEvenement.APPROUVE
                && evenement.getDateDebut().isAfter(LocalDateTime.now());
    }

    private void verifierProprietaire(Evenement evenement, Utilisateur organisateur) {
        if (organisateur.getRole() != Role.ORGANISATEUR
                || !evenement.getOrganisateur().getId().equals(organisateur.getId())) {
            throw ApiException.interdit("La liste d'attente n'est accessible qu'a l'organisateur de l'evenement");
        }
    }

    private DemandeAttente versDemande(EntreeListeAttente e, int rang) {
        return new DemandeAttente(e.getId(), e.getParticipant().getNom(), e.getNombrePlaces(), rang, e.getStatut(),
                e.getDateInscription(), e.getDateProposition(), e.getDateLimiteConfirmation(), e.getDateCloture());
    }
}
