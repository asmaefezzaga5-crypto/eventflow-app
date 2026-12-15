package com.eventflow.service;

/** Envoi d'une notification push vers un appareil identifie par son jeton FCM. */
public interface PushSender {

    void envoyer(String jeton, String titre, String contenu);
}
