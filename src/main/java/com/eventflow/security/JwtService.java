package com.eventflow.security;

import com.eventflow.domain.Utilisateur;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.io.Decoders;
import io.jsonwebtoken.security.Keys;
import java.util.Date;
import java.util.Optional;
import javax.crypto.SecretKey;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/** Generation et verification des jetons JWT (BNF-01). */
@Service
public class JwtService {

    private final SecretKey cle;
    private final long dureeMs;

    public JwtService(@Value("${eventflow.jwt.secret}") String secretBase64,
                      @Value("${eventflow.jwt.expiration-ms}") long dureeMs) {
        this.cle = Keys.hmacShaKeyFor(Decoders.BASE64.decode(secretBase64));
        this.dureeMs = dureeMs;
    }

    public String genererToken(Utilisateur utilisateur) {
        Date maintenant = new Date();
        return Jwts.builder()
                .subject(utilisateur.getEmail())
                .claim("role", utilisateur.getRole().name())
                .issuedAt(maintenant)
                .expiration(new Date(maintenant.getTime() + dureeMs))
                .signWith(cle)
                .compact();
    }

    /** Retourne l'email contenu dans le jeton, ou vide si le jeton est invalide ou expire. */
    public Optional<String> extraireEmail(String token) {
        try {
            Claims claims = Jwts.parser().verifyWith(cle).build().parseSignedClaims(token).getPayload();
            return Optional.ofNullable(claims.getSubject());
        } catch (JwtException | IllegalArgumentException e) {
            return Optional.empty();
        }
    }
}
