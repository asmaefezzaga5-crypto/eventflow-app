package com.eventflow.service;

import com.eventflow.domain.Evenement;
import com.eventflow.dto.ParticipantEvenement;
import com.eventflow.dto.StatistiquesEvenement;
import com.lowagie.text.Document;
import com.lowagie.text.DocumentException;
import com.lowagie.text.Element;
import com.lowagie.text.Font;
import com.lowagie.text.FontFactory;
import com.lowagie.text.PageSize;
import com.lowagie.text.Paragraph;
import com.lowagie.text.Phrase;
import com.lowagie.text.pdf.PdfPCell;
import com.lowagie.text.pdf.PdfPTable;
import com.lowagie.text.pdf.PdfWriter;
import java.io.ByteArrayOutputStream;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;
import org.springframework.stereotype.Service;

/** Rapport PDF d'un evenement : informations, statistiques et liste des participants (BF-31). */
@Service
public class RapportPdfService {

    private static final DateTimeFormatter DATE_HEURE = DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm");

    public byte[] generer(Evenement evenement, StatistiquesEvenement stats, List<ParticipantEvenement> participants) {
        Document document = new Document(PageSize.A4, 50, 50, 50, 50);
        ByteArrayOutputStream sortie = new ByteArrayOutputStream();
        try {
            PdfWriter.getInstance(document, sortie);
            document.open();

            Font titre = FontFactory.getFont(FontFactory.HELVETICA_BOLD, 20);
            Font section = FontFactory.getFont(FontFactory.HELVETICA_BOLD, 13);
            Font texte = FontFactory.getFont(FontFactory.HELVETICA, 11);
            Font gras = FontFactory.getFont(FontFactory.HELVETICA_BOLD, 10);
            Font petit = FontFactory.getFont(FontFactory.HELVETICA, 10);

            Paragraph entete = new Paragraph("Rapport d'evenement", titre);
            entete.setSpacingAfter(4);
            document.add(entete);
            Paragraph nom = new Paragraph(evenement.getTitre(), FontFactory.getFont(FontFactory.HELVETICA_BOLD, 15));
            nom.setSpacingAfter(12);
            document.add(nom);

            document.add(new Paragraph("Informations", section));
            PdfPTable infos = new PdfPTable(new float[] {2f, 5f});
            infos.setWidthPercentage(100);
            infos.setSpacingBefore(4);
            infos.setSpacingAfter(12);
            ligne(infos, "Categorie", evenement.getCategorie() == null ? "-" : evenement.getCategorie().getNom(), gras, texte);
            ligne(infos, "Debut", DATE_HEURE.format(evenement.getDateDebut()), gras, texte);
            ligne(infos, "Fin", DATE_HEURE.format(evenement.getDateFin()), gras, texte);
            ligne(infos, "Lieu", valeur(evenement.getAdresse()) + (evenement.getVille() == null ? "" : ", " + evenement.getVille()), gras, texte);
            ligne(infos, "Organisateur", evenement.getOrganisateur().getNom(), gras, texte);
            ligne(infos, "Statut", evenement.getStatut().name(), gras, texte);
            document.add(infos);

            document.add(new Paragraph("Statistiques", section));
            PdfPTable chiffres = new PdfPTable(new float[] {2f, 5f});
            chiffres.setWidthPercentage(100);
            chiffres.setSpacingBefore(4);
            chiffres.setSpacingAfter(12);
            ligne(chiffres, "Capacite", String.valueOf(stats.capacite()), gras, texte);
            ligne(chiffres, "Inscrits", stats.nbInscrits() + " (" + stats.tauxRemplissage() + " % de remplissage)", gras, texte);
            ligne(chiffres, "Presents", stats.nbPresents() + " (" + stats.tauxParticipation() + " % des inscrits)", gras, texte);
            ligne(chiffres, "Places restantes", String.valueOf(stats.placesRestantes()), gras, texte);
            ligne(chiffres, "Liste d'attente", String.valueOf(stats.nbListeAttente()), gras, texte);
            document.add(chiffres);

            document.add(new Paragraph("Participants (" + participants.size() + ")", section));
            PdfPTable liste = new PdfPTable(new float[] {4f, 5f, 1.6f, 1.8f});
            liste.setWidthPercentage(100);
            liste.setSpacingBefore(4);
            liste.setHeaderRows(1);
            for (String entete1 : new String[] {"Nom", "E-mail", "Places", "Presents"}) {
                PdfPCell cellule = cellule(entete1, gras);
                cellule.setBackgroundColor(new java.awt.Color(235, 238, 242));
                liste.addCell(cellule);
            }
            for (ParticipantEvenement p : participants) {
                liste.addCell(cellule(p.participant().getNom(), petit));
                liste.addCell(cellule(p.participant().getEmail(), petit));
                liste.addCell(cellule(String.valueOf(p.nombrePlaces()), petit));
                liste.addCell(cellule(String.valueOf(p.nbPresents()), petit));
            }
            document.add(liste);

            Paragraph pied = new Paragraph("Rapport genere le " + DATE_HEURE.format(LocalDateTime.now()), petit);
            pied.setAlignment(Element.ALIGN_RIGHT);
            pied.setSpacingBefore(16);
            document.add(pied);

            document.close();
        } catch (DocumentException e) {
            throw new IllegalStateException("Generation du rapport PDF impossible", e);
        }
        return sortie.toByteArray();
    }

    private void ligne(PdfPTable table, String libelle, String valeur, Font police1, Font police2) {
        table.addCell(cellule(libelle, police1));
        table.addCell(cellule(valeur, police2));
    }

    private PdfPCell cellule(String texte, Font police) {
        PdfPCell cellule = new PdfPCell(new Phrase(texte == null ? "" : texte, police));
        cellule.setPadding(5);
        return cellule;
    }

    private String valeur(String texte) {
        return texte == null ? "-" : texte;
    }
}
