package com.eventflow.websocket;

import com.eventflow.security.JwtService;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.http.HttpStatus;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.stereotype.Component;
import org.springframework.util.MultiValueMap;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.server.HandshakeInterceptor;
import org.springframework.web.util.UriComponentsBuilder;

/**
 * Securise la connexion WebSocket : jeton JWT valide (parametre {@code token}) et utilisateur
 * membre de la conversation (parametre {@code connexionId}). Sinon la connexion est refusee.
 */
@Component
public class ChatHandshakeInterceptor implements HandshakeInterceptor {

    public static final String ATTR_CONNEXION = "connexionId";

    private final JwtService jwtService;
    private final ChatAcces acces;

    public ChatHandshakeInterceptor(JwtService jwtService, ChatAcces acces) {
        this.jwtService = jwtService;
        this.acces = acces;
    }

    @Override
    public boolean beforeHandshake(ServerHttpRequest request, ServerHttpResponse response,
                                   WebSocketHandler wsHandler, Map<String, Object> attributes) {
        MultiValueMap<String, String> params =
                UriComponentsBuilder.fromUri(request.getURI()).build().getQueryParams();
        String token = premier(params, "token");
        Long connexionId = versLong(premier(params, "connexionId"));

        Optional<String> email = token == null ? Optional.empty() : jwtService.extraireEmail(token);
        if (email.isEmpty()) {
            response.setStatusCode(HttpStatus.UNAUTHORIZED);
            return false;
        }
        if (connexionId == null || !acces.peutSuivre(email.get(), connexionId)) {
            response.setStatusCode(HttpStatus.FORBIDDEN);
            return false;
        }
        attributes.put(ATTR_CONNEXION, connexionId);
        return true;
    }

    @Override
    public void afterHandshake(ServerHttpRequest request, ServerHttpResponse response,
                               WebSocketHandler wsHandler, Exception exception) {
        // rien a faire
    }

    private static String premier(MultiValueMap<String, String> params, String nom) {
        List<String> valeurs = params.get(nom);
        return valeurs == null || valeurs.isEmpty() ? null : valeurs.get(0);
    }

    private static Long versLong(String s) {
        try {
            return s == null ? null : Long.valueOf(s);
        } catch (NumberFormatException e) {
            return null;
        }
    }
}
