package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.eventflow.domain.Certificat;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Utilisateur;
import com.google.zxing.BinaryBitmap;
import com.google.zxing.RGBLuminanceSource;
import com.google.zxing.common.BitMatrix;
import com.google.zxing.common.HybridBinarizer;
import com.google.zxing.qrcode.QRCodeReader;
import com.lowagie.text.Rectangle;
import com.lowagie.text.pdf.PdfReader;
import com.lowagie.text.pdf.parser.PdfTextExtractor;
import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import java.util.Arrays;
import org.junit.jupiter.api.Test;
import java.nio.file.Files;
import java.nio.file.Path;

/** Mise en page du certificat : vrai PDF, contenu lisible, QR code de verification exact. */
class CertificatPdfDesignTest {

    private static final String NUMERO = "EF-1-2-ABCDEF123456";

    private Certificat certificat(String participant, String titre, String ville, LocalDateTime debut,
                                  LocalDateTime fin) {
        Utilisateur organisateur = new Utilisateur();
        organisateur.setNom("Ilham Benali");
        Utilisateur p = new Utilisateur();
        p.setNom(participant);
        Evenement e = new Evenement();
        e.setTitre(titre);
        e.setVille(ville);
        e.setOrganisateur(organisateur);
        e.setDateDebut(debut);
        e.setDateFin(fin);
        Certificat c = new Certificat();
        c.setNumero(NUMERO);
        c.setParticipant(p);
        c.setEvenement(e);
        c.setDateGeneration(LocalDateTime.of(2026, 12, 21, 10, 30));
        return c;
    }

    private Certificat standard() {
        return certificat("Sara El Amrani", "Conférence sur l'intelligence artificielle", "Tétouan",
                LocalDateTime.of(2027, 1, 20, 18, 30), LocalDateTime.of(2027, 1, 20, 21, 0));
    }

    private String texte(byte[] pdf) throws Exception {
        PdfReader lecteur = new PdfReader(pdf);
        return new PdfTextExtractor(lecteur).getTextFromPage(1).replaceAll("\\s+", " ");
    }

    @Test
    void le_certificat_est_un_vrai_pdf_d_une_page_en_paysage() throws Exception {
        byte[] pdf = new CertificatPdfService().generer(standard());

        assertEquals("%PDF", new String(pdf, 0, 4, StandardCharsets.US_ASCII));
        PdfReader lecteur = new PdfReader(pdf);
        assertEquals(1, lecteur.getNumberOfPages());
        Rectangle page = lecteur.getPageSize(1);
        assertTrue(page.getWidth() > page.getHeight(), "A4 paysage");
    }

    @Test
    void le_certificat_presente_toutes_les_informations() throws Exception {
        String texte = texte(new CertificatPdfService().generer(standard()));

        assertTrue(texte.contains("EventFlow"), texte);
        assertTrue(texte.contains("CERTIFICAT DE PARTICIPATION"), texte);
        assertTrue(texte.contains("Sara El Amrani"), texte);
        assertTrue(texte.contains("intelligence artificielle"), texte);
        assertTrue(texte.contains("Tétouan"), texte);
        assertTrue(texte.contains("janvier 2027"), texte);
        assertTrue(texte.contains("Ilham Benali"), texte);
        assertTrue(texte.contains("Délivré le"), texte);
        assertTrue(texte.contains("décembre 2026"), texte);
        assertTrue(texte.contains(NUMERO), texte);
        assertTrue(texte.contains("Vérifier"), texte);
    }

    @Test
    void le_qr_code_pointe_vers_la_page_de_verification_configuree() {
        CertificatPdfService configure = new CertificatPdfService("https://events.exemple.org/");
        assertEquals("https://events.exemple.org/verification/" + NUMERO, configure.contenuQr(NUMERO));
        assertEquals("https://events.exemple.org/verification/" + NUMERO,
                new CertificatPdfService("  https://events.exemple.org  ").contenuQr(NUMERO));
    }

    @Test
    void sans_url_publique_le_qr_code_ne_contient_que_le_numero() {
        assertEquals(NUMERO, new CertificatPdfService().contenuQr(NUMERO));
        assertEquals(NUMERO, new CertificatPdfService(null).contenuQr(NUMERO));
        assertEquals(NUMERO, new CertificatPdfService("   ").contenuQr(NUMERO));
    }

    @Test
    void le_qr_code_se_decode_exactement() throws Exception {
        String contenu = new CertificatPdfService("https://events.exemple.org").contenuQr(NUMERO);
        BitMatrix matrice = CertificatPdfService.matriceQr(contenu);

        int echelle = 6;
        int zoneCalme = 4;
        int cote = (matrice.getWidth() + 2 * zoneCalme) * echelle;
        int[] pixels = new int[cote * cote];
        Arrays.fill(pixels, 0xFFFFFFFF);
        for (int y = 0; y < matrice.getHeight(); y++) {
            for (int x = 0; x < matrice.getWidth(); x++) {
                if (matrice.get(x, y)) {
                    for (int dy = 0; dy < echelle; dy++) {
                        for (int dx = 0; dx < echelle; dx++) {
                            pixels[((y + zoneCalme) * echelle + dy) * cote + (x + zoneCalme) * echelle + dx] = 0xFF000000;
                        }
                    }
                }
            }
        }
        BinaryBitmap image = new BinaryBitmap(new HybridBinarizer(new RGBLuminanceSource(cote, cote, pixels)));

        assertEquals(contenu, new QRCodeReader().decode(image).getText());
    }

    @Test
    void un_evenement_sur_plusieurs_jours_indique_les_deux_dates() throws Exception {
        Certificat c = certificat("Omar Alaoui", "Festival", "Fès",
                LocalDateTime.of(2027, 3, 5, 9, 0), LocalDateTime.of(2027, 3, 7, 18, 0));

        String texte = texte(new CertificatPdfService().generer(c));

        assertTrue(texte.contains("du "), texte);
        assertTrue(texte.contains("mars 2027"), texte);
    }

    @Test
    void un_titre_tres_long_reste_sur_une_page_et_n_echoue_pas() throws Exception {
        String titre = "Conférence internationale sur les technologies émergentes et leurs applications dans "
                + "l'enseignement supérieur, la recherche scientifique et l'innovation industrielle au Maroc ".repeat(4);
        byte[] pdf = new CertificatPdfService().generer(certificat("Sara", titre, "Tétouan",
                LocalDateTime.of(2027, 1, 20, 18, 30), LocalDateTime.of(2027, 1, 20, 21, 0)));

        assertEquals(1, new PdfReader(pdf).getNumberOfPages());
    }

    @Test
    void un_nom_tres_long_est_reduit_pour_tenir_dans_la_page() throws Exception {
        byte[] pdf = new CertificatPdfService().generer(certificat("Mohammed Abdelkarim El Idrissi El Hassani Ben Abdallah",
                "Atelier", "Tanger", LocalDateTime.of(2027, 1, 20, 18, 30), LocalDateTime.of(2027, 1, 20, 21, 0)));

        assertEquals(1, new PdfReader(pdf).getNumberOfPages());
    }

    @Test
    void les_alphabets_non_latins_ne_font_pas_echouer_la_generation() throws Exception {
        byte[] pdf = new CertificatPdfService().generer(certificat("سارة العمراني", "ملتقى الذكاء الاصطناعي", "تطوان",
                LocalDateTime.of(2027, 1, 20, 18, 30), LocalDateTime.of(2027, 1, 20, 21, 0)));

        assertEquals(1, new PdfReader(pdf).getNumberOfPages());
        assertEquals("????", CertificatPdfService.nettoyer("سارة"));
        assertEquals("Tétouan « ok » ’", CertificatPdfService.nettoyer("Tétouan « ok » ’"));
        assertEquals("", CertificatPdfService.nettoyer(null));
    }

    @Test
    void les_champs_facultatifs_absents_ne_provoquent_pas_d_erreur() throws Exception {
        Certificat c = certificat("Sara", "Atelier", null, LocalDateTime.of(2027, 1, 20, 18, 30),
                LocalDateTime.of(2027, 1, 20, 21, 0));

        String texte = texte(new CertificatPdfService().generer(c));

        assertTrue(texte.contains("Atelier"), texte);
        assertTrue(!texte.contains("Lieu :"), texte);
    }
    @Test
    void un_exemple_de_certificat_est_ecrit_dans_target_pour_controle_visuel() throws Exception {
        byte[] pdf = new CertificatPdfService("https://exemple.invalid").generer(standard());

        Files.createDirectories(Path.of("target"));
        Files.write(Path.of("target", "certificat-exemple.pdf"), pdf);

        assertTrue(Files.size(Path.of("target", "certificat-exemple.pdf")) > 1000);
    }
}
