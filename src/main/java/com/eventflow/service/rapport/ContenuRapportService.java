package com.eventflow.service.rapport;

import com.eventflow.domain.Billet;
import com.eventflow.domain.EntreeListeAttente;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutAttente;
import com.eventflow.domain.StatutBillet;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.TypeRapport;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.PointSerie;
import com.eventflow.dto.StatistiquesDetaillees;
import com.eventflow.repository.BilletRepository;
import com.eventflow.repository.EntreeListeAttenteRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.ReservationRepository;
import com.eventflow.service.SuiviEvenementService;
import com.eventflow.service.rapport.ContenuRapport.Bloc;
import com.eventflow.service.rapport.ContenuRapport.Fiche;
import com.eventflow.service.rapport.ContenuRapport.Graphique;
import com.eventflow.service.rapport.ContenuRapport.Ligne;
import com.eventflow.service.rapport.ContenuRapport.Section;
import com.eventflow.service.rapport.ContenuRapport.Tableau;
import com.eventflow.service.rapport.ContenuRapport.Texte;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;

/**
 * Lit les donnees reelles et construit le contenu des rapports. Les droits sont controles par
 * {@link RapportGestionService} avant tout appel. Les chiffres reprennent ceux du tableau de bord.
 */
@Service
public class ContenuRapportService {

    private static final DateTimeFormatter DATE_HEURE = DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm");
    private static final DateTimeFormatter JOUR = DateTimeFormatter.ofPattern("dd/MM");
    private static final DateTimeFormatter JOUR_COMPLET = DateTimeFormatter.ofPattern("dd/MM/yyyy");
    private static final DateTimeFormatter MOIS = DateTimeFormatter.ofPattern("MM/yyyy");
    private static final DateTimeFormatter HEURE = DateTimeFormatter.ofPattern("dd/MM HH'h'");

    private final SuiviEvenementService suivi;
    private final EvenementRepository evenements;
    private final ReservationRepository reservations;
    private final BilletRepository billets;
    private final EntreeListeAttenteRepository attente;

    public ContenuRapportService(SuiviEvenementService suivi, EvenementRepository evenements,
                                 ReservationRepository reservations, BilletRepository billets,
                                 EntreeListeAttenteRepository attente) {
        this.suivi = suivi;
        this.evenements = evenements;
        this.reservations = reservations;
        this.billets = billets;
        this.attente = attente;
    }

    public ContenuRapport pourEvenement(Evenement e, TypeRapport type, Utilisateur demandeur) {
        return switch (type) {
            case GENERAL -> general(e, demandeur);
            case PARTICIPANTS -> participants(e);
            case FREQUENTATION -> frequentation(e, demandeur);
            case LISTE_ATTENTE -> listeAttente(e);
            case GLOBAL -> throw new IllegalArgumentException("Le rapport global ne porte pas sur un événement");
        };
    }

    private ContenuRapport general(Evenement e, Utilisateur demandeur) {
        StatistiquesDetaillees s = suivi.statistiquesDetaillees(e.getId(), demandeur);
        List<Billet> tous = billets.findByReservationEvenement(e);
        long inscrits = reservations.findByEvenementOrderByDateReservationAsc(e).stream()
                .filter(r -> r.getStatut() == StatutReservation.CONFIRMEE)
                .map(r -> r.getParticipant().getId()).distinct().count();

        List<Bloc> blocs = new ArrayList<>();
        blocs.add(new Section("Informations générales"));
        blocs.add(fiche(
                "Nom", e.getTitre(),
                "Description", texte(e.getDescription()),
                "Catégorie", e.getCategorie() == null ? "—" : e.getCategorie().getNom(),
                "Organisateur", e.getOrganisateur().getNom(),
                "Début", date(e.getDateDebut()),
                "Fin", date(e.getDateFin()),
                "Lieu", lieu(e),
                "Capacité totale", s.capacite()));
        blocs.add(new Section("Statistiques"));
        blocs.add(fiche(
                "Réservations (confirmées et annulées)", s.reservationsConfirmees() + s.reservationsAnnulees(),
                "Participants inscrits", inscrits,
                "Places réservées", s.placesReservees(),
                "Places disponibles", s.placesDisponibles(),
                "Participants présents", presents(tous),
                "Billets validés (entrées)", s.billetsUtilises(),
                "Billets absents", absents(s),
                "Réservations annulées", s.reservationsAnnulees(),
                "Taux de remplissage", pourcent(s.tauxRemplissage()),
                "Taux de présence", pourcent(s.tauxPresence())));

        List<String> synthese = new ArrayList<>();
        synthese.add(s.placesReservees() + " place(s) réservée(s) sur " + s.capacite() + ", soit "
                + pourcent(s.tauxRemplissage()) + " de remplissage.");
        synthese.add(s.billetsUtilises() + " entrée(s) validée(s), soit " + pourcent(s.tauxPresence())
                + " des billets non annulés.");
        if (!s.evenementTermine()) {
            synthese.add("L'événement n'est pas terminé : ces résultats sont provisoires.");
        }
        return contenu(TypeRapport.GENERAL, e, blocs, synthese);
    }

    private ContenuRapport participants(Evenement e) {
        Map<Long, List<Billet>> parReservation = billets.findByReservationEvenement(e).stream()
                .collect(Collectors.groupingBy(b -> b.getReservation().getId()));
        boolean termine = termine(e);
        List<Reservation> liste = reservations.findByEvenementOrderByDateReservationAsc(e);
        List<List<String>> lignes = new ArrayList<>();
        int numero = 1;
        for (Reservation r : liste) {
            List<Billet> siens = parReservation.getOrDefault(r.getId(), List.of());
            long utilises = siens.stream().filter(b -> b.getStatut() == StatutBillet.UTILISE).count();
            boolean annulee = r.getStatut() == StatutReservation.ANNULEE;
            String presence = utilises > 0 ? "Présent (" + utilises + "/" + r.getNombrePlaces() + ")"
                    : annulee ? "—" : termine ? "Absent" : "Pas encore entré";
            LocalDateTime validation = siens.stream().map(Billet::getDateValidation)
                    .filter(d -> d != null).min(LocalDateTime::compareTo).orElse(null);
            lignes.add(List.of(String.valueOf(numero++), r.getParticipant().getNom(), date(r.getDateReservation()),
                    String.valueOf(r.getNombrePlaces()), annulee ? "Annulée" : "Confirmée", presence,
                    date(validation)));
        }
        List<Bloc> blocs = new ArrayList<>();
        blocs.add(new Section("Participants (" + lignes.size() + " réservation(s))"));
        blocs.add(lignes.isEmpty() ? new Texte("Aucune réservation pour cet événement.")
                : new Tableau(List.of("N°", "Participant", "Réservé le", "Places", "Réservation", "Présence",
                        "1re validation"), new float[] {1f, 4f, 2.6f, 1.4f, 2.3f, 2.6f, 2.6f}, lignes));
        long confirmees = liste.stream().filter(r -> r.getStatut() == StatutReservation.CONFIRMEE).count();
        return contenu(TypeRapport.PARTICIPANTS, e, blocs, List.of(
                confirmees + " réservation(s) confirmée(s) et " + (liste.size() - confirmees) + " annulée(s)."));
    }

    private ContenuRapport frequentation(Evenement e, Utilisateur demandeur) {
        StatistiquesDetaillees s = suivi.statistiquesDetaillees(e.getId(), demandeur);
        long presents = presents(billets.findByReservationEvenement(e));
        List<Bloc> blocs = new ArrayList<>();
        blocs.add(new Section("Indicateurs"));
        blocs.add(fiche(
                "Entrées (billets validés)", s.billetsUtilises(),
                "Participants présents", presents,
                "Billets absents", absents(s),
                "Taux de présence", pourcent(s.tauxPresence())));

        blocs.add(new Section("Graphiques"));
        List<PointSerie> heures = s.entreesParHeure();
        List<String> etiquettes = heures.stream().map(p -> HEURE.format(p.instant())).toList();
        List<Integer> parHeure = heures.stream().map(PointSerie::valeur).toList();
        List<Integer> cumul = new ArrayList<>();
        int total = 0;
        for (int v : parHeure) {
            total += v;
            cumul.add(total);
        }
        blocs.add(new Graphique("Évolution cumulée des entrées", true, etiquettes, cumul));
        blocs.add(new Graphique("Entrées par heure", false, etiquettes, parHeure));
        blocs.add(new Graphique("Places réservées et entrées validées", false,
                List.of("Réservées", "Entrées"), List.of(s.placesReservees(), s.billetsUtilises())));

        String pointe = heures.stream().max((a, b) -> Integer.compare(a.valeur(), b.valeur()))
                .map(p -> "Heure de plus forte affluence : " + HEURE.format(p.instant()) + " (" + p.valeur()
                        + " entrée(s)).")
                .orElse("Aucune entrée n'a été enregistrée.");
        return contenu(TypeRapport.FREQUENTATION, e, blocs, List.of(
                s.billetsUtilises() + " entrée(s) validée(s), taux de présence de " + pourcent(s.tauxPresence())
                        + ".", pointe));
    }

    private ContenuRapport listeAttente(Evenement e) {
        List<EntreeListeAttente> demandes = attente.findByEvenementOrderByIdAsc(e);
        List<EntreeListeAttente> confirmees = demandes.stream()
                .filter(d -> d.getStatut() == StatutAttente.CONFIRMEE).toList();
        long promus = confirmees.stream().map(d -> d.getParticipant().getId()).distinct().count();
        int places = confirmees.stream().mapToInt(EntreeListeAttente::getNombrePlaces).sum();

        List<Bloc> blocs = new ArrayList<>();
        blocs.add(new Section("Indicateurs"));
        blocs.add(fiche(
                "Demandes au total", demandes.size(),
                "En attente", compter(demandes, StatutAttente.EN_ATTENTE),
                "Propositions envoyées", demandes.stream().filter(d -> d.getDateProposition() != null).count(),
                "Confirmées", confirmees.size(),
                "Expirées", compter(demandes, StatutAttente.EXPIREE),
                "Annulées", compter(demandes, StatutAttente.ANNULEE),
                "Participants promus", promus,
                "Places attribuées", places));
        blocs.add(new Section("Historique des demandes"));
        List<List<String>> lignes = new ArrayList<>();
        int numero = 1;
        for (EntreeListeAttente d : demandes) {
            lignes.add(List.of(String.valueOf(numero++), d.getParticipant().getNom(),
                    String.valueOf(d.getNombrePlaces()), libelle(d.getStatut()), date(d.getDateInscription()),
                    date(d.getDateProposition()), date(d.getDateCloture())));
        }
        blocs.add(lignes.isEmpty() ? new Texte("Aucune demande sur la liste d'attente.")
                : new Tableau(List.of("N°", "Participant", "Places", "Statut", "Demande", "Proposition", "Clôture"),
                        new float[] {1f, 4f, 1.4f, 2.4f, 2.6f, 2.6f, 2.6f}, lignes));
        return contenu(TypeRapport.LISTE_ATTENTE, e, blocs, List.of(
                demandes.size() + " demande(s), dont " + confirmees.size() + " confirmée(s) pour " + places
                        + " place(s)."));
    }

    /** Activite de la plateforme entre deux dates incluses. */
    public ContenuRapport global(LocalDate debut, LocalDate fin) {
        LocalDateTime de = debut.atStartOfDay();
        LocalDateTime a = fin.plusDays(1).atStartOfDay();
        List<Evenement> evs = evenements.findByDateDebutGreaterThanEqualAndDateDebutLessThan(de, a);
        List<Reservation> res = reservations.findByDateReservationGreaterThanEqualAndDateReservationLessThan(de, a);
        List<Billet> entrees = billets.findByStatutAndDateValidationGreaterThanEqualAndDateValidationLessThan(
                StatutBillet.UTILISE, de, a);
        long termines = evs.stream()
                .filter(e -> e.getStatut() != StatutEvenement.ANNULE && termine(e)).count();
        long annulees = res.stream().filter(r -> r.getStatut() == StatutReservation.ANNULEE).count();

        List<Bloc> blocs = new ArrayList<>();
        blocs.add(new Section("Événements commençant sur la période"));
        blocs.add(fiche(
                "Total", evs.size(),
                "Approuvés", evs.stream().filter(e -> e.getStatut() == StatutEvenement.APPROUVE).count(),
                "En attente", evs.stream().filter(e -> e.getStatut() == StatutEvenement.EN_ATTENTE).count(),
                "Terminés", termines));
        blocs.add(new Section("Activité sur la période"));
        blocs.add(fiche(
                "Réservations", res.size(),
                "dont annulées", annulees,
                "Participants présents", presents(entrees),
                "Billets validés", entrees.size()));

        boolean parMois = ChronoUnit.DAYS.between(debut, fin) > 62;
        blocs.add(new Section("Évolution de l'activité " + (parMois ? "(par mois)" : "(par jour)")));
        blocs.add(serie("Réservations créées", res.stream().map(Reservation::getDateReservation).toList(),
                debut, fin, parMois));
        blocs.add(serie("Entrées validées", entrees.stream().map(Billet::getDateValidation).toList(),
                debut, fin, parMois));

        String periode = "Du " + JOUR_COMPLET.format(debut) + " au " + JOUR_COMPLET.format(fin);
        return new ContenuRapport(TypeRapport.GLOBAL.libelle(), periode, null, LocalDateTime.now(), blocs, List.of(
                evs.size() + " événement(s), " + res.size() + " réservation(s) et " + entrees.size()
                        + " entrée(s) validée(s) sur la période."));
    }

    /** Une valeur par jour ou par mois de la periode (zero quand rien ne s'est produit). */
    private Graphique serie(String titre, List<LocalDateTime> instants, LocalDate debut, LocalDate fin,
                            boolean parMois) {
        DateTimeFormatter format = parMois ? MOIS : JOUR;
        Map<LocalDate, Integer> valeurs = new TreeMap<>();
        for (LocalDate d = parMois ? debut.withDayOfMonth(1) : debut; !d.isAfter(fin);
             d = parMois ? d.plusMonths(1) : d.plusDays(1)) {
            valeurs.put(d, 0);
        }
        for (LocalDateTime instant : instants) {
            LocalDate jour = instant.toLocalDate();
            valeurs.merge(parMois ? jour.withDayOfMonth(1) : jour, 1, Integer::sum);
        }
        return new Graphique(titre, true, valeurs.keySet().stream().map(format::format).toList(),
                List.copyOf(valeurs.values()));
    }

    private ContenuRapport contenu(TypeRapport type, Evenement e, List<Bloc> blocs, List<String> synthese) {
        return new ContenuRapport(type.libelle(), e.getTitre(), e.getOrganisateur().getNom(), LocalDateTime.now(),
                blocs, synthese);
    }

    private static Fiche fiche(Object... paires) {
        Map<String, String> valeurs = new LinkedHashMap<>();
        for (int i = 0; i < paires.length; i += 2) {
            valeurs.put(String.valueOf(paires[i]), String.valueOf(paires[i + 1]));
        }
        return new Fiche(valeurs.entrySet().stream().map(v -> new Ligne(v.getKey(), v.getValue())).toList());
    }

    private static long presents(List<Billet> liste) {
        return liste.stream().filter(b -> b.getStatut() == StatutBillet.UTILISE)
                .map(b -> b.getReservation().getParticipant().getId()).distinct().count();
    }

    private static long compter(List<EntreeListeAttente> demandes, StatutAttente statut) {
        return demandes.stream().filter(d -> d.getStatut() == statut).count();
    }

    private static boolean termine(Evenement e) {
        return e.getStatut() == StatutEvenement.TERMINE || e.getDateFin().isBefore(LocalDateTime.now());
    }

    private static String absents(StatistiquesDetaillees s) {
        return s.evenementTermine() ? String.valueOf(s.participantsAbsents()) : "Disponible après l'événement";
    }

    private static String libelle(StatutAttente statut) {
        return switch (statut) {
            case EN_ATTENTE -> "En attente";
            case PROPOSEE -> "Proposée";
            case CONFIRMEE -> "Confirmée";
            case EXPIREE -> "Expirée";
            case ANNULEE -> "Annulée";
        };
    }

    private static String lieu(Evenement e) {
        String lieu = java.util.stream.Stream.of(e.getAdresse(), e.getVille())
                .filter(v -> v != null && !v.isBlank()).collect(Collectors.joining(", "));
        return lieu.isEmpty() ? "—" : lieu;
    }

    private static String texte(String valeur) {
        return valeur == null || valeur.isBlank() ? "—" : valeur;
    }

    private static String date(LocalDateTime date) {
        return date == null ? "—" : DATE_HEURE.format(date);
    }

    private static String pourcent(double valeur) {
        return String.valueOf(valeur).replace('.', ',') + " %";
    }
}
