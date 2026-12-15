package com.eventflow.service;

import com.eventflow.domain.Certificat;
import com.eventflow.domain.Evenement;
import com.lowagie.text.Document;
import com.lowagie.text.DocumentException;
import com.lowagie.text.Element;
import com.lowagie.text.Font;
import com.lowagie.text.FontFactory;
import com.lowagie.text.PageSize;
import com.lowagie.text.Paragraph;
import com.lowagie.text.pdf.PdfContentByte;
import com.lowagie.text.pdf.PdfWriter;
import java.io.ByteArrayOutputStream;
import java.time.format.DateTimeFormatter;
import org.springframework.stereotype.Service;

/** Mise en page du certificat de participation au format PDF (A4 paysage). */
@Service
public class CertificatPdfService {

    private static final DateTimeFormatter DATE = DateTimeFormatter.ofPattern("dd/MM/yyyy");
    private static final DateTimeFormatter DATE_HEURE = DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm");

    public byte[] generer(Certificat certificat) {
        Evenement evenement = certificat.getEvenement();
        Document document = new Document(PageSize.A4.rotate(), 60, 60, 60, 60);
        ByteArrayOutputStream sortie = new ByteArrayOutputStream();
        try {
            PdfWriter writer = PdfWriter.getInstance(document, sortie);
            document.open();

            PdfContentByte contenu = writer.getDirectContentUnder();
            contenu.setLineWidth(3f);
            contenu.rectangle(25, 25, document.getPageSize().getWidth() - 50,
                    document.getPageSize().getHeight() - 50);
            contenu.stroke();

            Font police = FontFactory.getFont(FontFactory.HELVETICA, 14);
            Font gras = FontFactory.getFont(FontFactory.HELVETICA_BOLD, 14);

            ajouter(document, "EventFlow", FontFactory.getFont(FontFactory.HELVETICA_BOLD, 16), 10);
            ajouter(document, "CERTIFICAT DE PARTICIPATION", FontFactory.getFont(FontFactory.HELVETICA_BOLD, 32), 30);
            ajouter(document, "Ce certificat atteste que", police, 14);
            ajouter(document, certificat.getParticipant().getNom(),
                    FontFactory.getFont(FontFactory.HELVETICA_BOLD, 28), 14);
            ajouter(document, "a participe a l'evenement", police, 14);
            ajouter(document, evenement.getTitre(), FontFactory.getFont(FontFactory.HELVETICA_BOLD, 22), 10);

            StringBuilder details = new StringBuilder("du ")
                    .append(DATE_HEURE.format(evenement.getDateDebut()))
                    .append(" au ")
                    .append(DATE_HEURE.format(evenement.getDateFin()));
            if (evenement.getVille() != null && !evenement.getVille().isBlank()) {
                details.append(" - ").append(evenement.getVille());
            }
            ajouter(document, details.toString(), police, 30);

            ajouter(document, "Organise par " + evenement.getOrganisateur().getNom(), police, 6);
            ajouter(document, "Delivre le " + DATE.format(certificat.getDateGeneration()), police, 6);
            ajouter(document, "Certificat n° " + certificat.getNumero(), gras, 0);

            document.close();
        } catch (DocumentException e) {
            throw new IllegalStateException("Generation du PDF impossible", e);
        }
        return sortie.toByteArray();
    }

    private void ajouter(Document document, String texte, Font police, float espaceApres) throws DocumentException {
        Paragraph paragraphe = new Paragraph(texte, police);
        paragraphe.setAlignment(Element.ALIGN_CENTER);
        paragraphe.setSpacingAfter(espaceApres);
        document.add(paragraphe);
    }
}
