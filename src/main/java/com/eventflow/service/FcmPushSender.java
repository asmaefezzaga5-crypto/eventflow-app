package com.eventflow.service;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;
import jakarta.annotation.PostConstruct;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

/** Envoi reel via Firebase Cloud Messaging (active par eventflow.fcm.enabled=true). */
@Component
@ConditionalOnProperty(name = "eventflow.fcm.enabled", havingValue = "true")
public class FcmPushSender implements PushSender {

    private final String cheminIdentifiants;

    public FcmPushSender(@Value("${eventflow.fcm.credentials-path}") String cheminIdentifiants) {
        this.cheminIdentifiants = cheminIdentifiants;
    }

    @PostConstruct
    void initialiser() throws IOException {
        if (FirebaseApp.getApps().isEmpty()) {
            try (InputStream flux = new FileInputStream(cheminIdentifiants)) {
                FirebaseOptions options = FirebaseOptions.builder()
                        .setCredentials(GoogleCredentials.fromStream(flux))
                        .build();
                FirebaseApp.initializeApp(options);
            }
        }
    }

    @Override
    public void envoyer(String jeton, String titre, String contenu) {
        Message message = Message.builder()
                .setToken(jeton)
                .setNotification(com.google.firebase.messaging.Notification.builder()
                        .setTitle(titre)
                        .setBody(contenu)
                        .build())
                .build();
        try {
            FirebaseMessaging.getInstance().send(message);
        } catch (FirebaseMessagingException e) {
            throw new IllegalStateException("Echec de l'envoi FCM", e);
        }
    }
}
