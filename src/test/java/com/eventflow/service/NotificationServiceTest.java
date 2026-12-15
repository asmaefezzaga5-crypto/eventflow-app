package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import com.eventflow.domain.Notification;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.event.PushDemandeEvent;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.NotificationRepository;
import com.eventflow.repository.UtilisateurRepository;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;

@ExtendWith(MockitoExtension.class)
class NotificationServiceTest {

    @Mock
    private NotificationRepository notifications;
    @Mock
    private UtilisateurRepository utilisateurs;
    @Mock
    private ApplicationEventPublisher publisher;

    private NotificationService service;
    private Utilisateur sara;

    @BeforeEach
    void preparer() {
        service = new NotificationService(notifications, utilisateurs, publisher);
        sara = new Utilisateur();
        sara.setId(2L);
        lenient().when(notifications.save(any(Notification.class))).thenAnswer(inv -> inv.getArgument(0));
    }

    @Test
    void une_notification_est_enregistree_et_un_push_demande_si_le_jeton_existe() {
        sara.setJetonFcm("jeton-123");

        Notification n = service.notifier(sara, TypeNotification.CONFIRMATION, "Titre", "Contenu");

        assertEquals(TypeNotification.CONFIRMATION, n.getType());
        assertFalse(n.isLue());
        verify(publisher).publishEvent(any(PushDemandeEvent.class));
    }

    @Test
    void sans_jeton_la_notification_est_enregistree_sans_push() {
        service.notifier(sara, TypeNotification.RAPPEL, "Titre", "Contenu");

        verify(notifications).save(any(Notification.class));
        verify(publisher, never()).publishEvent(any(Object.class));
    }

    @Test
    void une_notification_ne_peut_etre_marquee_lue_que_par_son_destinataire() {
        Utilisateur autre = new Utilisateur();
        autre.setId(99L);
        Notification n = new Notification();
        n.setUtilisateur(sara);
        lenient().when(notifications.findById(5L)).thenReturn(Optional.of(n));

        assertThrows(ApiException.class, () -> service.marquerLue(5L, autre));
        assertTrue(service.marquerLue(5L, sara).isLue());
    }

    @Test
    void le_jeton_fcm_est_enregistre_sur_l_utilisateur() {
        assertTrue(service.enregistrerJeton(sara, "  abc  "));
        assertEquals("abc", sara.getJetonFcm());
        verify(utilisateurs).save(sara);
        assertThrows(ApiException.class, () -> service.enregistrerJeton(sara, " "));
    }
}
