package com.eventflow.security;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.eventflow.domain.Role;
import com.eventflow.domain.Utilisateur;
import java.util.Optional;
import org.junit.jupiter.api.Test;

class JwtServiceTest {

    private static final String SECRET = "YEwmAB7wU6mTDo9Yu9F3DrkPQBTOCWU2hmQH+PGohJFpTRhLTcAr7TFjfIZSmsHk";

    private Utilisateur utilisateur() {
        Utilisateur u = new Utilisateur();
        u.setEmail("ilham@eventflow.ma");
        u.setRole(Role.PARTICIPANT);
        return u;
    }

    @Test
    void le_token_contient_l_email_de_l_utilisateur() {
        JwtService service = new JwtService(SECRET, 60_000);
        String token = service.genererToken(utilisateur());
        assertEquals(Optional.of("ilham@eventflow.ma"), service.extraireEmail(token));
    }

    @Test
    void un_token_invalide_est_refuse() {
        JwtService service = new JwtService(SECRET, 60_000);
        assertTrue(service.extraireEmail("pas-un-jwt").isEmpty());
    }

    @Test
    void un_token_expire_est_refuse() {
        JwtService service = new JwtService(SECRET, -1_000);
        String token = service.genererToken(utilisateur());
        assertTrue(service.extraireEmail(token).isEmpty());
    }
}
