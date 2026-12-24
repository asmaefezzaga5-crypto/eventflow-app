package com.eventflow.service.rapport;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.lowagie.text.pdf.PdfReader;
import com.lowagie.text.pdf.parser.PdfTextExtractor;
import java.io.IOException;
import java.time.LocalDateTime;
import java.util.List;
import java.util.stream.IntStream;
import org.junit.jupiter.api.Test;

class MoteurPdfTest {

    @Test
    void grand_tableau_pagine_avec_entetes_repetes() throws IOException {
        List<List<String>> lignes = IntStream.range(0, 500)
                .mapToObj(i -> List.of(String.valueOf(i), "Élève numéro " + i)).toList();
        byte[] pdf = new MoteurPdf().generer(contenu(
                new ContenuRapport.Tableau(List.of("N°", "Participant"), new float[] {1f, 5f}, lignes)));

        PdfReader lecteur = new PdfReader(pdf);
        assertTrue(lecteur.getNumberOfPages() > 5);
        PdfTextExtractor texte = new PdfTextExtractor(lecteur);
        assertTrue(texte.getTextFromPage(3).contains("Participant"));
    }

    @Test
    void graphique_sans_donnees_reste_un_pdf_valide() throws IOException {
        byte[] pdf = new MoteurPdf().generer(contenu(
                new ContenuRapport.Graphique("Entrées", true, List.of(), List.of())));

        assertEquals(3, new PdfReader(pdf).getNumberOfPages());
    }

    private ContenuRapport contenu(ContenuRapport.Bloc bloc) {
        return new ContenuRapport("Rapport", "Conférence à Tétouan", "Ilham", LocalDateTime.now(),
                List.of(bloc), List.of("Synthèse."));
    }
}
