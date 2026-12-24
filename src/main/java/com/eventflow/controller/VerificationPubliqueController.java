package com.eventflow.controller;

import com.eventflow.dto.VerificationCertificat;
import com.eventflow.service.CertificatService;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.util.HtmlUtils;

/**
 * Verification publique d'un certificat (cible du QR code imprime sur le PDF). Aucune authentification : seules des
 * informations non sensibles sont exposees (evenement, dates, initiales du participant, jamais le nom complet).
 */
@RestController
public class VerificationPubliqueController {

    private static final int LONGUEUR_MAX_NUMERO = 80;
    private static final DateTimeFormatter JOUR = DateTimeFormatter.ofPattern("dd/MM/yyyy");

    private final CertificatService certificatService;

    public VerificationPubliqueController(CertificatService certificatService) {
        this.certificatService = certificatService;
    }

    /** Page lisible par un humain. */
    @GetMapping(value = "/verification/{numero}", produces = "text/html;charset=UTF-8")
    public ResponseEntity<String> page(@PathVariable String numero) {
        VerificationCertificat v = verifier(numero);
        return ResponseEntity.status(v.valide() ? HttpStatus.OK : HttpStatus.NOT_FOUND)
                .cacheControl(CacheControl.noStore())
                .header("X-Content-Type-Options", "nosniff")
                .header("Content-Security-Policy", "default-src 'none'; style-src 'unsafe-inline'")
                .body(html(v));
    }

    /** Meme verification au format JSON, pour une application. */
    @GetMapping(value = "/api/certificats/verifier/{numero}", produces = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<VerificationCertificat> json(@PathVariable String numero) {
        VerificationCertificat v = verifier(numero);
        return ResponseEntity.status(v.valide() ? HttpStatus.OK : HttpStatus.NOT_FOUND)
                .cacheControl(CacheControl.noStore())
                .body(v);
    }

    private VerificationCertificat verifier(String numero) {
        if (numero == null || numero.length() > LONGUEUR_MAX_NUMERO) {
            return new VerificationCertificat(false, null, null, null, null);
        }
        return certificatService.verifier(numero);
    }

    static String html(VerificationCertificat v) {
        String corps;
        if (v.valide()) {
            corps = "<h1 class=\"ok\">Certificat authentique</h1>"
                    + "<p>Ce certificat de participation a bien été délivré par EventFlow.</p>"
                    + "<dl>"
                    + "<dt>Numéro</dt><dd>" + echapper(v.numero()) + "</dd>"
                    + "<dt>Événement</dt><dd>" + echapper(v.evenementTitre()) + "</dd>"
                    + "<dt>Délivré le</dt><dd>" + echapper(dateLisible(v.dateGeneration())) + "</dd>"
                    + "<dt>Participant</dt><dd>" + echapper(v.participantNom()) + "</dd>"
                    + "</dl>"
                    + "<p class=\"note\">Seules les initiales du participant sont affichées : comparez-les avec "
                    + "le document présenté.</p>";
        } else {
            corps = "<h1 class=\"ko\">Certificat introuvable</h1>"
                    + "<p>Aucun certificat EventFlow ne correspond à ce numéro. Vérifiez le numéro ou le QR code "
                    + "du document.</p>";
        }
        return "<!DOCTYPE html><html lang=\"fr\"><head><meta charset=\"utf-8\">"
                + "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">"
                + "<title>Vérification de certificat · EventFlow</title><style>"
                + "body{font-family:Arial,Helvetica,sans-serif;background:#f7f8fd;color:#1e2130;margin:0;padding:24px}"
                + "main{max-width:520px;margin:0 auto;background:#fff;border:1px solid #d9dcee;border-radius:12px;"
                + "padding:24px}h1{font-size:22px;margin-top:0}.ok{color:#1b7f3b}.ko{color:#b3261e}"
                + "dt{font-weight:bold;margin-top:12px}dd{margin:2px 0 0 0}.note{color:#5f636e;font-size:13px}"
                + ".marque{color:#3f51b5;font-weight:bold;margin-bottom:12px}"
                + "</style></head><body><main><div class=\"marque\">EventFlow</div>" + corps + "</main></body></html>";
    }

    private static String dateLisible(String iso) {
        try {
            return LocalDateTime.parse(iso).format(JOUR);
        } catch (RuntimeException e) {
            return iso == null ? "" : iso;
        }
    }

    private static String echapper(String texte) {
        if (texte == null) {
            return "";
        }

        return texte
                .replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace("\"", "&quot;")
                .replace("'", "&#39;");
    }
}
