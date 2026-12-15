package com.eventflow.service;

import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Base64;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/**
 * Genere et verifie les QR Codes des billets (BF-14, BNF-02).
 * Format : EF1.&lt;identifiant aleatoire&gt;.&lt;signature HMAC-SHA256&gt; (Base64 URL, sans point).
 * Sans la cle du serveur, il est impossible de fabriquer un code valide.
 */
@Service
public class QrCodeService {

    private static final String PREFIXE = "EF1";
    private static final String ALGORITHME = "HmacSHA256";

    private final SecretKeySpec cle;
    private final SecureRandom aleatoire = new SecureRandom();

    public QrCodeService(@Value("${eventflow.qr.secret}") String secretBase64) {
        this.cle = new SecretKeySpec(Base64.getDecoder().decode(secretBase64), ALGORITHME);
    }

    public String generer() {
        byte[] octets = new byte[18];
        aleatoire.nextBytes(octets);
        String identifiant = Base64.getUrlEncoder().withoutPadding().encodeToString(octets);
        String charge = PREFIXE + "." + identifiant;
        return charge + "." + signer(charge);
    }

    /** Vrai si le code a bien ete emis par ce serveur (signature correcte). */
    public boolean estAuthentique(String code) {
        if (code == null) {
            return false;
        }
        String[] parties = code.split("\\.");
        if (parties.length != 3 || !PREFIXE.equals(parties[0])) {
            return false;
        }
        String attendue = signer(parties[0] + "." + parties[1]);
        return MessageDigest.isEqual(
                attendue.getBytes(StandardCharsets.UTF_8), parties[2].getBytes(StandardCharsets.UTF_8));
    }

    private String signer(String charge) {
        try {
            Mac mac = Mac.getInstance(ALGORITHME);
            mac.init(cle);
            byte[] signature = mac.doFinal(charge.getBytes(StandardCharsets.UTF_8));
            return Base64.getUrlEncoder().withoutPadding().encodeToString(signature);
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException("Signature HMAC impossible", e);
        }
    }
}
