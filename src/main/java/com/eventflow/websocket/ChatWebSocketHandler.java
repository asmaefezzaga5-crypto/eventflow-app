package com.eventflow.websocket;

import java.io.IOException;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.TextWebSocketHandler;

/**
 * Diffuse un evenement leger {"type":"message"} aux ecrans ouverts sur une conversation.
 * Le contenu des messages ne transite pas ici : le client recharge l'historique par GraphQL
 * (qui verifie les droits). Le client reste donc fonctionnel meme si le WebSocket tombe.
 */
@Component
public class ChatWebSocketHandler extends TextWebSocketHandler {

    private static final Logger LOG = LoggerFactory.getLogger(ChatWebSocketHandler.class);
    static final String EVENEMENT = "{\"type\":\"message\"}";

    private final Map<Long, Set<WebSocketSession>> abonnes = new ConcurrentHashMap<>();

    @Override
    public void afterConnectionEstablished(WebSocketSession session) {
        Long id = connexionDe(session);
        if (id != null) {
            abonnes.computeIfAbsent(id, k -> ConcurrentHashMap.newKeySet()).add(session);
        }
    }

    @Override
    public void afterConnectionClosed(WebSocketSession session, CloseStatus status) {
        Long id = connexionDe(session);
        if (id != null) {
            Set<WebSocketSession> sessions = abonnes.get(id);
            if (sessions != null) {
                sessions.remove(session);
                if (sessions.isEmpty()) {
                    abonnes.remove(id);
                }
            }
        }
    }

    @Override
    protected void handleTextMessage(WebSocketSession session, TextMessage message) throws IOException {
        if ("ping".equals(message.getPayload())) {
            synchronized (session) {
                session.sendMessage(new TextMessage("pong"));
            }
        }
    }

    public void notifierNouveauMessage(Long connexionId) {
        Set<WebSocketSession> sessions = abonnes.get(connexionId);
        if (sessions == null) {
            return;
        }
        for (WebSocketSession s : sessions) {
            try {
                synchronized (s) {
                    if (s.isOpen()) {
                        s.sendMessage(new TextMessage(EVENEMENT));
                    }
                }
            } catch (IOException | RuntimeException e) {
                LOG.debug("Envoi WebSocket impossible : {}", e.toString());
            }
        }
    }

    int nbAbonnes(Long connexionId) {
        Set<WebSocketSession> s = abonnes.get(connexionId);
        return s == null ? 0 : s.size();
    }

    private static Long connexionDe(WebSocketSession session) {
        Object v = session.getAttributes().get(ChatHandshakeInterceptor.ATTR_CONNEXION);
        return v instanceof Long l ? l : null;
    }
}
