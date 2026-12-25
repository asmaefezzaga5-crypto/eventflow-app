package com.eventflow.service.rapport;

import com.lowagie.text.Document;
import com.lowagie.text.DocumentException;
import com.lowagie.text.Element;
import com.lowagie.text.Font;
import com.lowagie.text.Image;
import com.lowagie.text.PageSize;
import com.lowagie.text.Paragraph;
import com.lowagie.text.Phrase;
import com.lowagie.text.Rectangle;
import com.lowagie.text.pdf.BaseFont;
import com.lowagie.text.pdf.ColumnText;
import com.lowagie.text.pdf.PdfContentByte;
import com.lowagie.text.pdf.PdfPCell;
import com.lowagie.text.pdf.PdfPTable;
import com.lowagie.text.pdf.PdfPageEventHelper;
import com.lowagie.text.pdf.PdfTemplate;
import com.lowagie.text.pdf.PdfWriter;
import java.awt.Color;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.time.format.DateTimeFormatter;
import org.springframework.stereotype.Component;

/** Mise en page commune : couverture, contenu pagine, graphiques vectoriels et synthese finale. */
@Component
public class MoteurPdf {

    private static final DateTimeFormatter DATE = DateTimeFormatter.ofPattern("dd/MM/yyyy 'à' HH:mm");
    private static final Color INDIGO = new Color(63, 81, 181);
    private static final Color PALE = new Color(232, 234, 246);
    private static final Color GRIS = new Color(110, 110, 120);

    private final BaseFont normal = police(BaseFont.HELVETICA);
    private final BaseFont gras = police(BaseFont.HELVETICA_BOLD);

    public byte[] generer(ContenuRapport contenu) {
        ByteArrayOutputStream sortie = new ByteArrayOutputStream();
        Document document = new Document(PageSize.A4, 45, 45, 65, 55);
        try {
            PdfWriter writer = PdfWriter.getInstance(document, sortie);
            writer.setPageEvent(new EnTetePied(contenu));
            document.open();
            couverture(document, writer, contenu);
            document.newPage();
            for (ContenuRapport.Bloc bloc : contenu.blocs()) {
                ajouter(document, writer, bloc);
            }
            synthese(document, contenu);
            document.close();
        } catch (DocumentException e) {
            throw new IllegalStateException("Génération du rapport PDF impossible", e);
        }
        return sortie.toByteArray();
    }

    private void couverture(Document document, PdfWriter writer, ContenuRapport c) throws DocumentException {
        PdfContentByte cb = writer.getDirectContent();
        Rectangle page = document.getPageSize();
        float centre = page.getWidth() / 2;
        cb.setColorFill(INDIGO);
        cb.rectangle(0, page.getHeight() - 260, page.getWidth(), 260);
        cb.fill();
        // Logo EventFlow dessine en vectoriel.
        cb.setColorFill(Color.WHITE);
        cb.roundRectangle(centre - 30, page.getHeight() - 120, 60, 60, 12);
        cb.fill();
        texte(cb, gras, 28, INDIGO, "EF", centre, page.getHeight() - 100, Element.ALIGN_CENTER);
        texte(cb, gras, 26, Color.WHITE, "EventFlow", centre, page.getHeight() - 165, Element.ALIGN_CENTER);

        // L'espacement avant le premier paragraphe d'une page est ignore : un bloc vide descend le texte.
        document.add(new Paragraph(240, " "));
        Paragraph titre = new Paragraph(c.titre(), new Font(gras, 24, Font.NORMAL, INDIGO));
        titre.setAlignment(Element.ALIGN_CENTER);
        document.add(titre);
        Paragraph sujet = new Paragraph(c.sujet(), new Font(gras, 16));
        sujet.setAlignment(Element.ALIGN_CENTER);
        sujet.setSpacingBefore(18);
        document.add(sujet);
        Paragraph infos = new Paragraph(
                (c.organisateur() == null ? "" : "Organisateur : " + c.organisateur() + "\n")
                        + "Généré le " + DATE.format(c.genereLe()),
                new Font(normal, 12, Font.NORMAL, GRIS));
        infos.setAlignment(Element.ALIGN_CENTER);
        infos.setSpacingBefore(30);
        document.add(infos);
    }

    private void ajouter(Document document, PdfWriter writer, ContenuRapport.Bloc bloc) throws DocumentException {
        if (bloc instanceof ContenuRapport.Section s) {
            titreSection(document, s.titre());
        } else if (bloc instanceof ContenuRapport.Texte t) {
            document.add(new Paragraph(t.texte(), new Font(normal, 10.5f)));
        } else if (bloc instanceof ContenuRapport.Fiche f) {
            document.add(fiche(f));
        } else if (bloc instanceof ContenuRapport.Tableau t) {
            document.add(tableau(t));
        } else if (bloc instanceof ContenuRapport.Graphique g) {
            document.add(graphique(writer, g));
        }
    }

    private PdfPTable fiche(ContenuRapport.Fiche f) {
        PdfPTable table = new PdfPTable(new float[] {2f, 3f});
        table.setWidthPercentage(100);
        table.setSpacingBefore(4);
        table.setSplitLate(false);
        for (ContenuRapport.Ligne l : f.lignes()) {
            table.addCell(cellule(l.libelle(), new Font(gras, 10), PALE));
            table.addCell(cellule(l.valeur(), new Font(normal, 10), null));
        }
        return table;
    }

    private PdfPTable tableau(ContenuRapport.Tableau t) throws DocumentException {
        PdfPTable table = new PdfPTable(t.largeurs());
        table.setWidthPercentage(100);
        table.setSpacingBefore(4);
        table.setHeaderRows(1);
        table.setSplitLate(false);
        for (String entete : t.entetes()) {
            table.addCell(cellule(entete, new Font(gras, 9, Font.NORMAL, Color.WHITE), INDIGO));
        }
        int rang = 0;
        for (var ligne : t.lignes()) {
            Color fond = rang++ % 2 == 1 ? PALE : null;
            for (String valeur : ligne) {
                table.addCell(cellule(valeur, new Font(normal, 9), fond));
            }
        }
        return table;
    }

    private void titreSection(Document document, String titre) throws DocumentException {
        Paragraph p = new Paragraph(titre, new Font(gras, 14, Font.NORMAL, INDIGO));
        p.setSpacingBefore(14);
        p.setSpacingAfter(6);
        document.add(p);
    }

    private PdfPCell cellule(String texte, Font police, Color fond) {
        PdfPCell cellule = new PdfPCell(new Phrase(texte == null ? "" : texte, police));
        cellule.setPadding(5);
        cellule.setBorderColor(new Color(200, 202, 215));
        if (fond != null) {
            cellule.setBackgroundColor(fond);
        }
        return cellule;
    }

    /** Graphique d'une seule serie ; les valeurs viennent exclusivement du contenu fourni. */
    private PdfPTable graphique(PdfWriter writer, ContenuRapport.Graphique g) throws DocumentException {
        float largeur = 500;
        float hauteur = 200;
        float x0 = 35;
        float y0 = 30;
        float h = hauteur - y0 - 25;
        PdfTemplate t = writer.getDirectContent().createTemplate(largeur, hauteur);
        texte(t, gras, 10, Color.BLACK, g.titre(), 0, hauteur - 10, Element.ALIGN_LEFT);

        int n = g.valeurs().size();
        if (n == 0) {
            texte(t, normal, 10, GRIS, "Aucune donnée disponible.", largeur / 2, hauteur / 2, Element.ALIGN_CENTER);
        } else {
            int max = Math.max(1, g.valeurs().stream().mapToInt(Integer::intValue).max().orElse(1));
            float pas = (largeur - x0) / n;
            t.setColorStroke(GRIS);
            t.setLineWidth(0.5f);
            t.moveTo(x0, y0 + h);
            t.lineTo(x0, y0);
            t.lineTo(largeur, y0);
            t.stroke();
            texte(t, normal, 8, GRIS, String.valueOf(max), x0 - 4, y0 + h - 3, Element.ALIGN_RIGHT);
            texte(t, normal, 8, GRIS, "0", x0 - 4, y0 - 3, Element.ALIGN_RIGHT);

            int saut = Math.max(1, (int) Math.ceil(n / 8.0));
            for (int i = 0; i < n; i++) {
                float x = x0 + pas * i + pas / 2;
                float y = y0 + h * g.valeurs().get(i) / max;
                if (!g.courbe()) {
                    float l = Math.min(40, pas * 0.7f);
                    t.setColorFill(INDIGO);
                    t.rectangle(x - l / 2, y0, l, y - y0);
                    t.fill();
                } else {
                    if (i > 0) {
                        t.setColorStroke(INDIGO);
                        t.setLineWidth(1.5f);
                        t.moveTo(x - pas, y0 + h * g.valeurs().get(i - 1) / max);
                        t.lineTo(x, y);
                        t.stroke();
                    }
                    t.setColorFill(INDIGO);
                    t.circle(x, y, 2);
                    t.fill();
                }
                if (i % saut == 0) {
                    texte(t, normal, 7, GRIS, g.etiquettes().get(i), x, y0 - 12, Element.ALIGN_CENTER);
                    texte(t, gras, 8, Color.BLACK, String.valueOf(g.valeurs().get(i)), x, y + 5,
                            Element.ALIGN_CENTER);
                }
            }
        }
        PdfPTable bloc = new PdfPTable(1);
        bloc.setWidthPercentage(100);
        bloc.setSpacingBefore(10);
        PdfPCell cellule = new PdfPCell(Image.getInstance(t), true);
        cellule.setBorder(Rectangle.NO_BORDER);
        bloc.addCell(cellule);
        return bloc;
    }

    private void synthese(Document document, ContenuRapport c) throws DocumentException {
        document.newPage();
        titreSection(document, "Synthèse");
        for (String phrase : c.synthese()) {
            Paragraph p = new Paragraph("• " + phrase, new Font(normal, 11));
            p.setSpacingAfter(5);
            document.add(p);
        }
        Paragraph mention = new Paragraph("Généré le " + DATE.format(c.genereLe())
                + "\nRapport généré automatiquement par EventFlow", new Font(normal, 10, Font.NORMAL, GRIS));
        mention.setSpacingBefore(30);
        document.add(mention);
    }

    private static void texte(PdfContentByte cb, BaseFont police, float taille, Color couleur, String texte,
                              float x, float y, int alignement) {
        cb.beginText();
        cb.setFontAndSize(police, taille);
        cb.setColorFill(couleur);
        cb.showTextAligned(alignement, texte, x, y, 0);
        cb.endText();
    }

    private static BaseFont police(String nom) {
        try {
            return BaseFont.createFont(nom, BaseFont.WINANSI, BaseFont.NOT_EMBEDDED);
        } catch (DocumentException | IOException e) {
            throw new IllegalStateException("Police PDF indisponible", e);
        }
    }

    /** En-tete, pied et « Page X sur Y » (le total est ecrit a la fermeture). La couverture n'en a pas. */
    private class EnTetePied extends PdfPageEventHelper {

        private final ContenuRapport contenu;
        private PdfTemplate total;

        EnTetePied(ContenuRapport contenu) {
            this.contenu = contenu;
        }

        @Override
        public void onOpenDocument(PdfWriter writer, Document document) {
            total = writer.getDirectContent().createTemplate(30, 12);
        }

        @Override
        public void onEndPage(PdfWriter writer, Document document) {
            if (writer.getPageNumber() == 1) {
                return;
            }
            PdfContentByte cb = writer.getDirectContent();
            Rectangle page = document.getPageSize();
            float haut = page.getHeight() - 35;
            String sujet = contenu.sujet().length() > 60 ? contenu.sujet().substring(0, 59) + "…" : contenu.sujet();
            ColumnText.showTextAligned(cb, Element.ALIGN_LEFT,
                    new Phrase("EventFlow · " + contenu.titre(), new Font(gras, 8, Font.NORMAL, INDIGO)), 45, haut, 0);
            ColumnText.showTextAligned(cb, Element.ALIGN_RIGHT,
                    new Phrase(sujet, new Font(normal, 8, Font.NORMAL, GRIS)), page.getWidth() - 45, haut, 0);
            texte(cb, normal, 8, GRIS, "Page " + writer.getPageNumber() + " sur ", page.getWidth() - 63, 30,
                    Element.ALIGN_RIGHT);
            cb.addTemplate(total, page.getWidth() - 63, 30);
        }

        @Override
        public void onCloseDocument(PdfWriter writer, Document document) {
            // Selon la version de la bibliotheque, le numero courant est deja celui de la page suivante.
            texte(total, normal, 8, GRIS, String.valueOf(writer.getPageNumber() - 1), 0, 0, Element.ALIGN_LEFT);
        }
    }
}
