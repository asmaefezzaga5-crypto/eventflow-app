package com.eventflow.service;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.Meteo;
import com.eventflow.repository.NotificationAlerteRepository;
import com.eventflow.repository.ReservationAlerteRepository;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Alerte meteo (BF-37) : pour chaque evenement approuve qui commence dans les 72 h, si la prevision est
 * defavorable (pluie, vent, orage, chaleur), les participants confirmes et l'organisateur recoivent
 * une notification (et un push FCM s'ils ont un jeton). Une seule alerte par personne et par evenement.
 */
@Service
public class AlerteMeteoService {

    static final int HORIZON_HEURES = 72;
    private static final DateTimeFormatter FORMAT = DateTimeFormatter.ofPattern("dd/MM/yyyy 'a' HH:mm");

    private final ReservationAlerteRepository reservations;
    private final NotificationAlerteRepository dejaEnvoyees;
    private final MeteoService meteoService;
    private final NotificationService notifications;

    public AlerteMeteoService(ReservationAlerteRepository reservations,
                              NotificationAlerteRepository dejaEnvoyees,
                              MeteoService meteoService,
                              NotificationService notifications) {
        this.reservations = reservations;
        this.dejaEnvoyees = dejaEnvoyees;
        this.meteoService = meteoService;
        this.notifications = notifications;
    }

    /** Verification automatique (toutes les heures a la minute 30 par defaut). */
    @Scheduled(cron = "${eventflow.meteo.alertes-cron:0 30 * * * *}")
    @Transactional
    public void verifierAutomatiquement() {
        envoyerAlertes(false);
    }

    /**
     * @param simuler vrai = mode test : une alerte est envoyee meme si la meteo est correcte
     *                (titre marque « test », sans protection contre les doublons)
     * @return nombre de notifications creees
     */
    @Transactional
    public int envoyerAlertes(boolean simuler) {
        LocalDateTime maintenant = LocalDateTime.now();
        List<Reservation> concernees = reservations.aAlerter(StatutReservation.CONFIRMEE,
                StatutEvenement.APPROUVE, maintenant, maintenant.plusHours(HORIZON_HEURES));

        Map<Long, Evenement> evenements = new LinkedHashMap<>();
        Map<Long, Map<Long, Utilisateur>> destinataires = new LinkedHashMap<>();
        concernees.forEach(r -> ajouterDestinataires(r, evenements, destinataires));

        int envoyees = 0;
        for (Evenement e : evenements.values()) {
            Optional<Meteo> prevision = meteoService.prevision(e)
                    .filter(m -> simuler || m.alerte() != null);
            if (prevision.isPresent()) {
                envoyees += alerter(e, prevision.get(), destinataires.get(e.getId()).values(), simuler);
            }
        }
        return envoyees;
    }

    private void ajouterDestinataires(Reservation r, Map<Long, Evenement> evenements,
                                      Map<Long, Map<Long, Utilisateur>> destinataires) {
        Evenement e = r.getEvenement();
        evenements.putIfAbsent(e.getId(), e);
        Map<Long, Utilisateur> liste = destinataires.computeIfAbsent(e.getId(), k -> new LinkedHashMap<>());
        liste.put(r.getParticipant().getId(), r.getParticipant());
        Utilisateur orga = e.getOrganisateur();
        if (orga != null) {
            liste.put(orga.getId(), orga);
        }
    }

    /** Notifie les destinataires d'un evenement et retourne le nombre de notifications creees. */
    private int alerter(Evenement e, Meteo meteo, Iterable<Utilisateur> destinataires, boolean simuler) {
        String detail = meteo.alerte() != null ? meteo.alerte() : "Simulation : " + meteo.libelle();
        String titre = (simuler ? "Alerte meteo (test) : " : "Alerte meteo : ") + e.getTitre();
        String contenu = "Meteo defavorable prevue pour « " + e.getTitre() + " » le "
                + FORMAT.format(e.getDateDebut()) + " : " + detail + ".";
        int envoyees = 0;
        for (Utilisateur u : destinataires) {
            if (!simuler && dejaEnvoyees.existsByUtilisateurAndTypeAndTitre(
                    u, TypeNotification.ALERTE_METEO, titre)) {
                continue;
            }
            notifications.notifier(u, TypeNotification.ALERTE_METEO, titre, contenu);
            envoyees++;
        }
        return envoyees;
    }
}
