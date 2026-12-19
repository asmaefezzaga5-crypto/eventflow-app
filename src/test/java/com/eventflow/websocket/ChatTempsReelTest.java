package com.eventflow.websocket;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.eventflow.domain.Connexion;
import com.eventflow.domain.StatutConnexion;
import com.eventflow.domain.StatutUtilisateur;
import com.eventflow.domain.Utilisateur;
import com.eventflow.repository.ConnexionRepository;
import com.eventflow.repository.UtilisateurRepository;
import com.eventflow.security.JwtService;
import java.net.URI;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;

class ChatTempsReelTest {

    private static Utilisateur user(long id, String email, StatutUtilisateur statut) {
        Utilisateur u = new Utilisateur();
        u.setId(id);
        u.setEmail(email);
        u.setStatut(statut);
        return u;
    }

    private static Connexion connexion(Utilisateur a, Utilisateur b, StatutConnexion statut) {
        Connexion c = new Connexion();
        c.setDemandeur(a);
        c.setDestinataire(b);
        c.setStatut(statut);
        return c;
    }

    // ------------------------------------------------------------ ChatAcces

    @Test
    void membreDuneConnexionAccepteePeutSuivre() {
        UtilisateurRepository ur = mock(UtilisateurRepository.class);
        ConnexionRepository cr = mock(ConnexionRepository.class);
        Utilisateur sara = user(1, "sara@x.ma", StatutUtilisateur.ACTIF);
        Utilisateur karim = user(2, "karim@x.ma", StatutUtilisateur.ACTIF);
        when(ur.findByEmail("sara@x.ma")).thenReturn(Optional.of(sara));
        when(cr.findById(10L)).thenReturn(Optional.of(connexion(karim, sara, StatutConnexion.ACCEPTEE)));

        assertTrue(new ChatAcces(ur, cr).peutSuivre("sara@x.ma", 10L));
    }

    @Test
    void nonMembreNePeutPasSuivre() {
        UtilisateurRepository ur = mock(UtilisateurRepository.class);
        ConnexionRepository cr = mock(ConnexionRepository.class);
        Utilisateur intrus = user(3, "intrus@x.ma", StatutUtilisateur.ACTIF);
        when(ur.findByEmail("intrus@x.ma")).thenReturn(Optional.of(intrus));
        when(cr.findById(10L)).thenReturn(Optional.of(connexion(
                user(1, "sara@x.ma", StatutUtilisateur.ACTIF),
                user(2, "karim@x.ma", StatutUtilisateur.ACTIF), StatutConnexion.ACCEPTEE)));

        assertFalse(new ChatAcces(ur, cr).peutSuivre("intrus@x.ma", 10L));
    }

    @Test
    void connexionNonAccepteeOuUtilisateurSuspenduRefuses() {
        UtilisateurRepository ur = mock(UtilisateurRepository.class);
        ConnexionRepository cr = mock(ConnexionRepository.class);
        Utilisateur sara = user(1, "sara@x.ma", StatutUtilisateur.ACTIF);
        Utilisateur karim = user(2, "karim@x.ma", StatutUtilisateur.SUSPENDU);
        when(ur.findByEmail("sara@x.ma")).thenReturn(Optional.of(sara));
        when(ur.findByEmail("karim@x.ma")).thenReturn(Optional.of(karim));
        when(cr.findById(10L)).thenReturn(Optional.of(connexion(karim, sara, StatutConnexion.EN_ATTENTE)));
        when(cr.findById(11L)).thenReturn(Optional.of(connexion(karim, sara, StatutConnexion.ACCEPTEE)));

        ChatAcces acces = new ChatAcces(ur, cr);
        assertFalse(acces.peutSuivre("sara@x.ma", 10L));  // pas acceptee
        assertFalse(acces.peutSuivre("karim@x.ma", 11L)); // suspendu
        assertFalse(acces.peutSuivre(null, 11L));
    }

    // ------------------------------------------------------ HandshakeInterceptor

    private static boolean handshake(ChatHandshakeInterceptor it, String uri, Map<String, Object> attrs,
                                     ServerHttpResponse resp) {
        ServerHttpRequest req = mock(ServerHttpRequest.class);
        when(req.getURI()).thenReturn(URI.create(uri));
        return it.beforeHandshake(req, resp, null, attrs);
    }

    @Test
    void jetonInvalideEstRefuseEn401() {
        JwtService jwt = mock(JwtService.class);
        ChatAcces acces = mock(ChatAcces.class);
        when(jwt.extraireEmail("mauvais")).thenReturn(Optional.empty());
        ServerHttpResponse resp = mock(ServerHttpResponse.class);

        boolean ok = handshake(new ChatHandshakeInterceptor(jwt, acces),
                "ws://h/ws/chat?token=mauvais&connexionId=10", new HashMap<>(), resp);

        assertFalse(ok);
        verify(resp).setStatusCode(HttpStatus.UNAUTHORIZED);
        verify(acces, never()).peutSuivre(any(), any());
    }

    @Test
    void jetonValideMaisPasMembreEstRefuseEn403() {
        JwtService jwt = mock(JwtService.class);
        ChatAcces acces = mock(ChatAcces.class);
        when(jwt.extraireEmail("ok")).thenReturn(Optional.of("intrus@x.ma"));
        when(acces.peutSuivre("intrus@x.ma", 10L)).thenReturn(false);
        ServerHttpResponse resp = mock(ServerHttpResponse.class);

        boolean ok = handshake(new ChatHandshakeInterceptor(jwt, acces),
                "ws://h/ws/chat?token=ok&connexionId=10", new HashMap<>(), resp);

        assertFalse(ok);
        verify(resp).setStatusCode(HttpStatus.FORBIDDEN);
    }

    @Test
    void membreAvecJetonValideEstAccepte() {
        JwtService jwt = mock(JwtService.class);
        ChatAcces acces = mock(ChatAcces.class);
        when(jwt.extraireEmail("ok")).thenReturn(Optional.of("sara@x.ma"));
        when(acces.peutSuivre("sara@x.ma", 10L)).thenReturn(true);
        Map<String, Object> attrs = new HashMap<>();

        boolean ok = handshake(new ChatHandshakeInterceptor(jwt, acces),
                "ws://h/ws/chat?token=ok&connexionId=10", attrs, mock(ServerHttpResponse.class));

        assertTrue(ok);
        assertEquals(10L, attrs.get(ChatHandshakeInterceptor.ATTR_CONNEXION));
    }

    @Test
    void connexionIdIllisibleEstRefuse() {
        JwtService jwt = mock(JwtService.class);
        when(jwt.extraireEmail("ok")).thenReturn(Optional.of("sara@x.ma"));
        ServerHttpResponse resp = mock(ServerHttpResponse.class);

        boolean ok = handshake(new ChatHandshakeInterceptor(jwt, mock(ChatAcces.class)),
                "ws://h/ws/chat?token=ok&connexionId=abc", new HashMap<>(), resp);

        assertFalse(ok);
        verify(resp).setStatusCode(HttpStatus.FORBIDDEN);
    }

    // ------------------------------------------------------------- Handler

    private static WebSocketSession session(long connexionId) {
        WebSocketSession s = mock(WebSocketSession.class);
        Map<String, Object> attrs = new HashMap<>();
        attrs.put(ChatHandshakeInterceptor.ATTR_CONNEXION, connexionId);
        when(s.getAttributes()).thenReturn(attrs);
        when(s.isOpen()).thenReturn(true);
        return s;
    }

    @Test
    void seuleLaConversationConcerneeEstPrevenue() throws Exception {
        ChatWebSocketHandler h = new ChatWebSocketHandler();
        WebSocketSession a = session(10L);
        WebSocketSession b = session(20L);
        h.afterConnectionEstablished(a);
        h.afterConnectionEstablished(b);

        h.notifierNouveauMessage(10L);

        verify(a).sendMessage(new TextMessage(ChatWebSocketHandler.EVENEMENT));
        verify(b, never()).sendMessage(any(TextMessage.class));
    }

    @Test
    void sessionFermeeEstRetiree() {
        ChatWebSocketHandler h = new ChatWebSocketHandler();
        WebSocketSession a = session(10L);
        h.afterConnectionEstablished(a);
        assertEquals(1, h.nbAbonnes(10L));

        h.afterConnectionClosed(a, org.springframework.web.socket.CloseStatus.NORMAL);

        assertEquals(0, h.nbAbonnes(10L));
        h.notifierNouveauMessage(10L); // ne doit pas lever d'exception
    }
}
