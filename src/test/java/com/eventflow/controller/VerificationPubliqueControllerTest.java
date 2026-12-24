package com.eventflow.controller;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.eventflow.dto.VerificationCertificat;
import com.eventflow.service.CertificatService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

@ExtendWith(MockitoExtension.class)
class VerificationPubliqueControllerTest {

    @Mock
    private CertificatService certificatService;

    private VerificationPubliqueController controleur;

    @BeforeEach
    void preparer() {
        controleur = new VerificationPubliqueController(certificatService);
    }

    private VerificationCertificat valide(String titre) {
        return new VerificationCertificat(true, "EF-10-2-ABCDEF123456", "S. E. A.", titre, "2026-12-21T10:30:00");
    }

    @Test
    void un_certificat_authentique_affiche_ses_informations_non_sensibles() {
        when(certificatService.verifier("EF-10-2-ABCDEF123456")).thenReturn(valide("Conférence IA"));

        ResponseEntity<String> reponse = controleur.page("EF-10-2-ABCDEF123456");

        assertEquals(HttpStatus.OK, reponse.getStatusCode());
        String html = reponse.getBody();
        assertNotNull(html);
        assertTrue(html.contains("Certificat authentique"));
        assertTrue(html.contains("Conférence IA"));
        assertTrue(html.contains("S. E. A."));
        assertTrue(html.contains("21/12/2026"));
        assertFalse(html.contains("Amrani"), "le nom complet n'est jamais affiche");
    }

    @Test
    void un_certificat_inconnu_renvoie_404_sans_reprendre_la_saisie() {
        when(certificatService.verifier("<script>alert(1)</script>"))
                .thenReturn(new VerificationCertificat(false, "<script>alert(1)</script>", null, null, null));

        ResponseEntity<String> reponse = controleur.page("<script>alert(1)</script>");

        assertEquals(HttpStatus.NOT_FOUND, reponse.getStatusCode());
        assertTrue(reponse.getBody().contains("Certificat introuvable"));
        assertFalse(reponse.getBody().contains("alert(1)"), "la saisie n'est jamais reprise dans la page");
    }

    @Test
    void les_donnees_affichees_sont_echappees() {
        when(certificatService.verifier("EF-1")).thenReturn(valide("<b>x</b> & y"));

        String html = controleur.page("EF-1").getBody();

        assertTrue(html.contains("&lt;b&gt;x&lt;/b&gt; &amp; y"), html);
        assertFalse(html.contains("<b>x</b>"));
    }

    @Test
    void la_page_est_protegee_contre_la_mise_en_cache_et_les_scripts() {
        when(certificatService.verifier("EF-1")).thenReturn(valide("Conférence IA"));

        ResponseEntity<String> reponse = controleur.page("EF-1");

        assertTrue(reponse.getHeaders().getCacheControl().contains("no-store"));
        assertEquals("nosniff", reponse.getHeaders().getFirst("X-Content-Type-Options"));
        assertTrue(reponse.getHeaders().getFirst("Content-Security-Policy").contains("default-src 'none'"));
    }

    @Test
    void un_numero_trop_long_est_refuse_sans_interroger_la_base() {
        ResponseEntity<String> reponse = controleur.page("A".repeat(81));

        assertEquals(HttpStatus.NOT_FOUND, reponse.getStatusCode());
        verify(certificatService, never()).verifier(anyString());
    }

    @Test
    void la_version_json_suit_les_memes_regles() {
        when(certificatService.verifier("EF-10-2-ABCDEF123456")).thenReturn(valide("Conférence IA"));
        when(certificatService.verifier("INCONNU")).thenReturn(new VerificationCertificat(false, "INCONNU", null, null, null));

        ResponseEntity<VerificationCertificat> ok = controleur.json("EF-10-2-ABCDEF123456");
        ResponseEntity<VerificationCertificat> ko = controleur.json("INCONNU");

        assertEquals(HttpStatus.OK, ok.getStatusCode());
        assertEquals("S. E. A.", ok.getBody().participantNom());
        assertEquals(HttpStatus.NOT_FOUND, ko.getStatusCode());
        assertFalse(ko.getBody().valide());
    }
}
