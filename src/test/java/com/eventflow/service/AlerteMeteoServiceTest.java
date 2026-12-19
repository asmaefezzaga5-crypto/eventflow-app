package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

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
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class AlerteMeteoServiceTest {

    @Mock
    private ReservationAlerteRepository reservations;
    @Mock
    private NotificationAlerteRepository dejaEnvoyees;
    @Mock
    private MeteoService meteoService;
    @Mock
    private NotificationService notifications;

    private AlerteMeteoService service;
    private Utilisateur sara;
    private Utilisateur karim;
    private Utilisateur orga;
    private Evenement hackathon;

    @BeforeEach
    void init() {
        service = new AlerteMeteoService(reservations, dejaEnvoyees, meteoService, notifications);
        sara = utilisateur(1L);
        karim = utilisateur(2L);
        orga = utilisateur(3L);
        hackathon = new Evenement();
        hackathon.setId(10L);
        hackathon.setTitre("Hackathon");
        hackathon.setDateDebut(LocalDateTime.now().plusHours(24));
        hackathon.setStatut(StatutEvenement.APPROUVE);
        hackathon.setOrganisateur(orga);
    }

    private static Utilisateur utilisateur(Long id) {
        Utilisateur u = new Utilisateur();
        u.setId(id);
        return u;
    }

    private Reservation reservation(Utilisateur participant) {
        Reservation r = new Reservation();
        r.setParticipant(participant);
        r.setEvenement(hackathon);
        r.setStatut(StatutReservation.CONFIRMEE);
        return r;
    }

    private void donnerReservations(Reservation... liste) {
        when(reservations.aAlerter(eq(StatutReservation.CONFIRMEE), eq(StatutEvenement.APPROUVE),
                any(), any())).thenReturn(List.of(liste));
    }

    private static Meteo pluie() {
        return new Meteo(61, "Pluie", 8, 13, 85, 20, "Forte probabilite de pluie (85 %)");
    }

    private static Meteo beauTemps() {
        return new Meteo(0, "Ciel degage", 10, 20, 5, 10, null);
    }

    @Test
    void alerteLesParticipantsEtLOrganisateur() {
        donnerReservations(reservation(sara), reservation(karim));
        when(meteoService.prevision(hackathon)).thenReturn(Optional.of(pluie()));
        when(dejaEnvoyees.existsByUtilisateurAndTypeAndTitre(any(), any(), anyString())).thenReturn(false);

        int n = service.envoyerAlertes(false);

        assertEquals(3, n);
        verify(notifications).notifier(eq(sara), eq(TypeNotification.ALERTE_METEO), eq("Alerte meteo : Hackathon"),
                anyString());
        verify(notifications).notifier(eq(karim), eq(TypeNotification.ALERTE_METEO), anyString(), anyString());
        verify(notifications).notifier(eq(orga), eq(TypeNotification.ALERTE_METEO), anyString(), anyString());
    }

    @Test
    void lePrefixeEtLeContenuMentionnentLEvenementEtLAlerte() {
        donnerReservations(reservation(sara));
        when(meteoService.prevision(hackathon)).thenReturn(Optional.of(pluie()));
        when(dejaEnvoyees.existsByUtilisateurAndTypeAndTitre(any(), any(), anyString())).thenReturn(false);

        service.envoyerAlertes(false);

        ArgumentCaptor<String> contenu = ArgumentCaptor.forClass(String.class);
        verify(notifications, times(2)).notifier(any(), eq(TypeNotification.ALERTE_METEO), anyString(),
                contenu.capture());
        String texte = contenu.getAllValues().get(0);
        assertEquals(true, texte.contains("Hackathon"));
        assertEquals(true, texte.contains("Forte probabilite de pluie (85 %)"));
    }

    @Test
    void neFaitRienSiLaMeteoEstBonne() {
        donnerReservations(reservation(sara));
        when(meteoService.prevision(hackathon)).thenReturn(Optional.of(beauTemps()));

        assertEquals(0, service.envoyerAlertes(false));

        verify(notifications, never()).notifier(any(), any(), anyString(), anyString());
    }

    @Test
    void neFaitRienSansPrevisionDisponible() {
        donnerReservations(reservation(sara));
        when(meteoService.prevision(hackathon)).thenReturn(Optional.empty());

        assertEquals(0, service.envoyerAlertes(false));

        verify(notifications, never()).notifier(any(), any(), anyString(), anyString());
    }

    @Test
    void neFaitRienSansReservation() {
        when(reservations.aAlerter(any(), any(), any(), any())).thenReturn(List.of());

        assertEquals(0, service.envoyerAlertes(false));

        verify(meteoService, never()).prevision(any());
    }

    @Test
    void neRenvoiePasUneAlerteDejaEnvoyee() {
        donnerReservations(reservation(sara), reservation(karim));
        when(meteoService.prevision(hackathon)).thenReturn(Optional.of(pluie()));
        when(dejaEnvoyees.existsByUtilisateurAndTypeAndTitre(eq(sara), any(), anyString())).thenReturn(true);
        when(dejaEnvoyees.existsByUtilisateurAndTypeAndTitre(eq(karim), any(), anyString())).thenReturn(false);
        when(dejaEnvoyees.existsByUtilisateurAndTypeAndTitre(eq(orga), any(), anyString())).thenReturn(false);

        int n = service.envoyerAlertes(false);

        assertEquals(2, n);
        verify(notifications, never()).notifier(eq(sara), any(), anyString(), anyString());
    }

    @Test
    void unParticipantQuiEstAussiOrganisateurNeRecoitQuUneAlerte() {
        donnerReservations(reservation(orga));
        when(meteoService.prevision(hackathon)).thenReturn(Optional.of(pluie()));
        when(dejaEnvoyees.existsByUtilisateurAndTypeAndTitre(any(), any(), anyString())).thenReturn(false);

        assertEquals(1, service.envoyerAlertes(false));
    }

    @Test
    void leModeTestEnvoieMemeSansMeteoDefavorable() {
        donnerReservations(reservation(sara));
        when(meteoService.prevision(hackathon)).thenReturn(Optional.of(beauTemps()));

        int n = service.envoyerAlertes(true);

        assertEquals(2, n);
        verify(notifications).notifier(eq(sara), eq(TypeNotification.ALERTE_METEO),
                eq("Alerte meteo (test) : Hackathon"), anyString());
        verify(dejaEnvoyees, never()).existsByUtilisateurAndTypeAndTitre(any(), any(), anyString());
    }

    @Test
    void laVerificationAutomatiqueNeSimulePas() {
        donnerReservations(reservation(sara));
        when(meteoService.prevision(hackathon)).thenReturn(Optional.of(beauTemps()));

        service.verifierAutomatiquement();

        verify(notifications, never()).notifier(any(), any(), anyString(), anyString());
    }
}
