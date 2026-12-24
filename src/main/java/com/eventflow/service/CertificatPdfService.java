package com.eventflow.service;

import com.lowagie.text.Rectangle;
import com.eventflow.domain.Certificat;
import com.eventflow.domain.Evenement;
import com.google.zxing.BarcodeFormat;
import com.google.zxing.EncodeHintType;
import com.google.zxing.WriterException;
import com.google.zxing.common.BitMatrix;
import com.google.zxing.qrcode.QRCodeWriter;
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel;
import com.lowagie.text.Document;
import com.lowagie.text.DocumentException;
import com.lowagie.text.PageSize;
import com.lowagie.text.pdf.BaseFont;
import com.lowagie.text.pdf.PdfContentByte;
import com.lowagie.text.pdf.PdfWriter;
import jakarta.annotation.PostConstruct;
import java.awt.Color;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.Charset;
import java.nio.charset.CharsetEncoder;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/**
 * Certificat de participation au format PDF (A4 paysage), dessine integralement en vectoriel : logo EventFlow,
 * titre, participant, evenement, mention de l'organisateur avec ligne de signature, sceau et QR code de verification.
 *
 * <p>Le QR code contient l'adresse de la page publique de verification ({@code <public-url>/verification/<numero>}).
 * L'adresse publique vient de la configuration externe {@code eventflow.public-url} (jamais ecrite en dur) ; tant
 * qu'elle est vide, le QR code ne contient que le numero du certificat.
 *
 * <p>Limite : les polices standard du PDF couvrent l'alphabet latin (accents compris). Les caracteres d'autres
 * alphabets sont remplaces par « ? » plutot que de faire echouer la generation.
 */
@Service
public class CertificatPdfService {

    private static final Logger LOG = LoggerFactory.getLogger(CertificatPdfService.class);

    private static final Color INDIGO = new Color(63, 81, 181);
    private static final Color OR = new Color(201, 162, 39);
    private static final Color FOND = new Color(247, 248, 253);
    private static final Color GRIS = new Color(95, 99, 110);
    private static final Color ENCRE = new Color(30, 33, 48);

    private static final Locale FR = Locale.FRENCH;
    private static final DateTimeFormatter JOUR_LONG = DateTimeFormatter.ofPattern("EEEE d MMMM yyyy", FR);
    private static final DateTimeFormatter JOUR_COURT = DateTimeFormatter.ofPattern("d MMMM yyyy", FR);
    private static final DateTimeFormatter HEURE = DateTimeFormatter.ofPattern("HH:mm", FR);

    private static final CharsetEncoder WIN_1252 = Charset.forName("windows-1252").newEncoder();

    private final String urlPublique;

    @Autowired
    public CertificatPdfService(@Value("${eventflow.public-url:}") String urlPublique) {
        this.urlPublique = urlPublique == null ? "" : urlPublique.trim();
    }

    /** Sans adresse publique : le QR code ne contient que le numero (utilise par les tests unitaires). */
    public CertificatPdfService() {
        this("");
    }

    @PostConstruct
    void avertirSiUrlPubliqueAbsente() {
        if (urlPublique.isEmpty()) {
            LOG.warn("eventflow.public-url n'est pas configure : le QR code des certificats ne contient que le "
                    + "numero. Renseignez EVENTFLOW_PUBLIC_URL (URL HTTPS publique) au deploiement.");
        }
    }

    /** Contenu du QR code : adresse de la page de verification, ou numero seul si l'URL publique est absente. */
    String contenuQr(String numero) {
        String base = urlPublique;
        while (base.endsWith("/")) {
            base = base.substring(0, base.length() - 1);
        }
        return base.isEmpty() ? numero : base + "/verification/" + numero;
    }

    static BitMatrix matriceQr(String contenu) {
        Map<EncodeHintType, Object> options = new EnumMap<>(EncodeHintType.class);
        options.put(EncodeHintType.ERROR_CORRECTION, ErrorCorrectionLevel.M);
        options.put(EncodeHintType.MARGIN, 0);
        options.put(EncodeHintType.CHARACTER_SET, "UTF-8");
        try {
            return new QRCodeWriter().encode(contenu, BarcodeFormat.QR_CODE, 0, 0, options);
        } catch (WriterException e) {
            throw new IllegalStateException("Generation du QR code impossible", e);
        }
    }

    public byte[] generer(Certificat certificat) {
        Evenement evenement = certificat.getEvenement();
        Document document = new Document(
        new Rectangle(0, 0, PageSize.A4.getHeight(), PageSize.A4.getWidth()),
        0, 0, 0, 0
        );
        ByteArrayOutputStream sortie = new ByteArrayOutputStream();
        try {
            PdfWriter writer = PdfWriter.getInstance(document, sortie);
            document.addTitle("Certificat de participation " + certificat.getNumero());
            document.addAuthor("EventFlow");
            document.addCreator("EventFlow");
            document.open();
            PdfContentByte cb = writer.getDirectContent();
            float largeur = document.getPageSize().getWidth();
            float hauteur = document.getPageSize().getHeight();
            Polices p = new Polices();

            fond(cb, largeur, hauteur);
            logo(cb, p, largeur / 2, hauteur - 92);

            // titre
            texte(cb, p.titre, 34, INDIGO, "CERTIFICAT DE PARTICIPATION", largeur / 2, hauteur - 190);
            filetOr(cb, largeur / 2, hauteur - 206);

            // participant
            texte(cb, p.romain, 15, GRIS, "Ce certificat atteste que", largeur / 2, hauteur - 240);
            String nom = nettoyer(certificat.getParticipant().getNom());
            float tailleNom = tailleAjustee(p.nomParticipant, nom, 38, 22, 620);
            texte(cb, p.nomParticipant, tailleNom, ENCRE, nom, largeur / 2, hauteur - 284);
            cb.setLineWidth(0.8f);
            cb.setColorStroke(OR);
            float demiLigne = Math.min(310, p.nomParticipant.getWidthPoint(nom, tailleNom) / 2 + 30);
            cb.moveTo(largeur / 2 - demiLigne, hauteur - 294);
            cb.lineTo(largeur / 2 + demiLigne, hauteur - 294);
            cb.stroke();

            // evenement
            texte(cb, p.romain, 15, GRIS, "a participé à l'événement", largeur / 2, hauteur - 322);
            float y = hauteur - 352;
            for (String ligne : lignes(p.gras, nettoyer(evenement.getTitre()), 24, 640, 2)) {
                texte(cb, p.gras, 24, INDIGO, ligne, largeur / 2, y);
                y -= 28;
            }
            y -= 2;
            texte(cb, p.normal, 13, ENCRE, nettoyer(dates(evenement)), largeur / 2, y);
            String lieu = lieu(evenement);
            if (!lieu.isEmpty()) {
                y -= 18;
                texte(cb, p.normal, 13, ENCRE, nettoyer(lieu), largeur / 2, y);
            }

            // signature de l'organisateur
            float xSignature = 195;
            cb.setLineWidth(0.8f);
            cb.setColorStroke(GRIS);
            cb.moveTo(xSignature - 95, 118);
            cb.lineTo(xSignature + 95, 118);
            cb.stroke();
            texte(cb, p.gras, 12, ENCRE, nettoyer(evenement.getOrganisateur().getNom()), xSignature, 102);
            texte(cb, p.normal, 9, GRIS, "Organisateur de l'événement", xSignature, 89);
            texte(cb, p.normal, 8, GRIS, "Délivré par EventFlow pour le compte de l'organisateur", xSignature, 76);

            // sceau et date de delivrance
            sceau(cb, p, largeur / 2, 118);
            texte(cb, p.normal, 10, ENCRE, "Délivré le " + JOUR_COURT.format(certificat.getDateGeneration()),
                    largeur / 2, 62);

            // QR code de verification
            float cote = 84;
            float xQr = largeur - 150;
            qrCode(cb, contenuQr(certificat.getNumero()), xQr - cote / 2, 72, cote);
            texte(cb, p.gras, 8, INDIGO, "Vérifier l'authenticité", xQr, 60);
            texte(cb, p.normal, 8, ENCRE, "N° " + certificat.getNumero(), xQr, 49);

            writer.setPageEmpty(false);
            document.close();
        } catch (DocumentException | IOException e) {
            throw new IllegalStateException("Generation du PDF impossible", e);
        }
        return sortie.toByteArray();
    }

    // ---------------------------------------------------------------- dessin

    private void fond(PdfContentByte cb, float l, float h) {
        cb.setColorFill(FOND);
        cb.rectangle(0, 0, l, h);
        cb.fill();
        cb.setColorStroke(INDIGO);
        cb.setLineWidth(3f);
        cb.rectangle(25, 25, l - 50, h - 50);
        cb.stroke();
        cb.setColorStroke(OR);
        cb.setLineWidth(0.8f);
        cb.rectangle(34, 34, l - 68, h - 68);
        cb.stroke();
    }

    /** Logo EventFlow : calendrier marque d'une coche, avec le nom et la signature de la plateforme. */
    private void logo(PdfContentByte cb, Polices p, float centreX, float y) {
        float carre = 46;
        float largeurNom = p.gras.getWidthPoint("EventFlow", 30);
        float x = centreX - (carre + 12 + largeurNom) / 2; // logo + nom centres ensemble
        cb.setColorFill(INDIGO);
        cb.roundRectangle(x, y, carre, carre, 10);
        cb.fill();
        // corps du calendrier
        cb.setColorFill(Color.WHITE);
        cb.roundRectangle(x + 9, y + 8, carre - 18, carre - 18, 3);
        cb.fill();
        // bandeau et anneaux
        cb.setColorFill(OR);
        cb.rectangle(x + 9, y + carre - 19, carre - 18, 7);
        cb.fill();
        cb.setColorStroke(Color.WHITE);
        cb.setLineWidth(2.2f);
        cb.moveTo(x + 17, y + carre - 8);
        cb.lineTo(x + 17, y + carre - 13);
        cb.moveTo(x + carre - 17, y + carre - 8);
        cb.lineTo(x + carre - 17, y + carre - 13);
        cb.stroke();
        // coche
        cb.setColorStroke(INDIGO);
        cb.setLineWidth(2.6f);
        cb.moveTo(x + 15, y + 19);
        cb.lineTo(x + 21, y + 14);
        cb.lineTo(x + 31, y + 25);
        cb.stroke();

        cb.beginText();
        cb.setColorFill(INDIGO);
        cb.setFontAndSize(p.gras, 30);
        cb.showTextAligned(PdfContentByte.ALIGN_LEFT, "EventFlow", x + carre + 12, y + 18, 0);
        cb.endText();
        texte(cb, p.normal, 10, GRIS, "Plateforme intelligente de gestion des événements", centreX, y - 18);
    }

    private void filetOr(PdfContentByte cb, float centreX, float y) {
        cb.setColorStroke(OR);
        cb.setLineWidth(1.2f);
        cb.moveTo(centreX - 140, y);
        cb.lineTo(centreX - 12, y);
        cb.moveTo(centreX + 12, y);
        cb.lineTo(centreX + 140, y);
        cb.stroke();
        cb.setColorFill(OR);
        cb.moveTo(centreX, y + 5);
        cb.lineTo(centreX + 6, y);
        cb.lineTo(centreX, y - 5);
        cb.lineTo(centreX - 6, y);
        cb.closePath();
        cb.fill();
    }

    private void sceau(PdfContentByte cb, Polices p, float cx, float cy) {
        cb.setColorStroke(OR);
        cb.setLineWidth(2f);
        cb.circle(cx, cy, 34);
        cb.stroke();
        cb.setLineWidth(0.7f);
        cb.circle(cx, cy, 29);
        cb.stroke();
        texte(cb, p.gras, 8, OR, "EVENTFLOW", cx, cy + 6);
        texte(cb, p.gras, 9, INDIGO, "CERTIFIÉ", cx, cy - 6);
    }

    private void qrCode(PdfContentByte cb, String contenu, float x, float y, float cote) {
        BitMatrix matrice = matriceQr(contenu);
        int n = matrice.getWidth();
        float marge = 5;
        cb.setColorFill(Color.WHITE);
        cb.roundRectangle(x - marge, y - marge, cote + 2 * marge, cote + 2 * marge, 4);
        cb.fill();
        float module = cote / n;
        cb.setColorFill(Color.BLACK);
        for (int ligne = 0; ligne < n; ligne++) {
            for (int colonne = 0; colonne < n; colonne++) {
                if (matrice.get(colonne, ligne)) {
                    cb.rectangle(x + colonne * module, y + (n - 1 - ligne) * module, module + 0.15f, module + 0.15f);
                }
            }
        }
        cb.fill();
    }

    private void texte(PdfContentByte cb, BaseFont police, float taille, Color couleur, String texte, float x, float y) {
        cb.beginText();
        cb.setColorFill(couleur);
        cb.setFontAndSize(police, taille);
        cb.showTextAligned(PdfContentByte.ALIGN_CENTER, texte, x, y, 0);
        cb.endText();
    }

    // ---------------------------------------------------------------- contenu

    private String dates(Evenement e) {
        LocalDate debut = e.getDateDebut().toLocalDate();
        LocalDate fin = e.getDateFin().toLocalDate();
        if (debut.equals(fin)) {
            return "le " + JOUR_LONG.format(e.getDateDebut()) + " de " + HEURE.format(e.getDateDebut())
                    + " à " + HEURE.format(e.getDateFin());
        }
        return "du " + JOUR_LONG.format(e.getDateDebut()) + " au " + JOUR_LONG.format(e.getDateFin());
    }

    private String lieu(Evenement e) {
        List<String> parties = new ArrayList<>();
        if (e.getAdresse() != null && !e.getAdresse().isBlank()) {
            parties.add(e.getAdresse().trim());
        }
        if (e.getVille() != null && !e.getVille().isBlank()) {
            parties.add(e.getVille().trim());
        }
        return parties.isEmpty() ? "" : "Lieu : " + String.join(", ", parties);
    }

    /** Remplace les caracteres que les polices standard ne savent pas dessiner (autres alphabets) par « ? ». */
    static String nettoyer(String texte) {
        if (texte == null) {
            return "";
        }
        StringBuilder propre = new StringBuilder();
        for (char c : texte.toCharArray()) {
            if (Character.isISOControl(c)) {
                propre.append(' ');
            } else if (WIN_1252.canEncode(c)) {
                propre.append(c);
            } else {
                propre.append('?');
            }
        }
        return propre.toString().trim();
    }

    private float tailleAjustee(BaseFont police, String texte, float max, float min, float largeurMax) {
        float taille = max;
        while (taille > min && police.getWidthPoint(texte, taille) > largeurMax) {
            taille -= 1;
        }
        return taille;
    }

    /** Coupe un texte en au plus {@code maxLignes} lignes ; la derniere est abregee par « … » si besoin. */
    private List<String> lignes(BaseFont police, String texte, float taille, float largeurMax, int maxLignes) {
        List<String> lignes = new ArrayList<>();
        StringBuilder courante = new StringBuilder();
        for (String mot : texte.split("\\s+")) {
            String essai = courante.length() == 0 ? mot : courante + " " + mot;
            if (police.getWidthPoint(essai, taille) <= largeurMax || courante.length() == 0) {
                courante = new StringBuilder(essai);
            } else {
                lignes.add(courante.toString());
                courante = new StringBuilder(mot);
            }
        }
        lignes.add(courante.toString());
        if (lignes.size() > maxLignes) {
            lignes = new ArrayList<>(lignes.subList(0, maxLignes));
            lignes.set(maxLignes - 1, raccourcir(police, lignes.get(maxLignes - 1) + " …", taille, largeurMax));
        }
        List<String> sures = new ArrayList<>();
        for (String ligne : lignes) {
            sures.add(raccourcir(police, ligne, taille, largeurMax));
        }
        return sures;
    }

    private String raccourcir(BaseFont police, String ligne, float taille, float largeurMax) {
        String courant = ligne;
        while (courant.length() > 1 && police.getWidthPoint(courant, taille) > largeurMax) {
            courant = courant.substring(0, courant.length() - 2).trim() + "…";
        }
        return courant;
    }

    /** Polices standard du PDF (aucun fichier externe), encodees en Windows-1252 pour les accents francais. */
    private static final class Polices {
        final BaseFont normal;
        final BaseFont gras;
        final BaseFont romain;
        final BaseFont titre;
        final BaseFont nomParticipant;

        Polices() throws DocumentException, IOException {
            normal = BaseFont.createFont(BaseFont.HELVETICA, BaseFont.WINANSI, false);
            gras = BaseFont.createFont(BaseFont.HELVETICA_BOLD, BaseFont.WINANSI, false);
            romain = BaseFont.createFont(BaseFont.TIMES_ITALIC, BaseFont.WINANSI, false);
            titre = BaseFont.createFont(BaseFont.TIMES_BOLD, BaseFont.WINANSI, false);
            nomParticipant = BaseFont.createFont(BaseFont.TIMES_BOLDITALIC, BaseFont.WINANSI, false);
        }
    }
}
