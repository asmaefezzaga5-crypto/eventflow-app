package com.eventflow.service.rapport;

import com.eventflow.exception.ApiException;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.NoSuchFileException;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/** Fichiers PDF dans un dossier configurable, sous des noms aleatoires. */
@Component
public class StockageRapports {

    private final Path dossier;

    public StockageRapports(@Value("${eventflow.rapports.dossier:./data/rapports}") String dossier) {
        this.dossier = Path.of(dossier).toAbsolutePath().normalize();
    }

    /** Ecrit le fichier et retourne son nom de stockage. */
    public String enregistrer(byte[] pdf) {
        String nom = UUID.randomUUID() + ".pdf";
        try {
            Files.createDirectories(dossier);
            Path temporaire = Files.createTempFile(dossier, "rapport", ".part");
            try {
                Files.write(temporaire, pdf);
                Files.move(temporaire, chemin(nom), StandardCopyOption.ATOMIC_MOVE);
            } finally {
                Files.deleteIfExists(temporaire);
            }
            return nom;
        } catch (IOException e) {
            throw new UncheckedIOException("Enregistrement du rapport impossible", e);
        }
    }

    public byte[] lire(String nom) {
        try {
            return Files.readAllBytes(chemin(nom));
        } catch (NoSuchFileException e) {
            throw ApiException.introuvable("Le fichier de ce rapport n'existe plus");
        } catch (IOException e) {
            throw new UncheckedIOException("Lecture du rapport impossible", e);
        }
    }

    public void supprimer(String nom) {
        try {
            Files.deleteIfExists(chemin(nom));
        } catch (IOException e) {
            throw new UncheckedIOException("Suppression du rapport impossible", e);
        }
    }

    private Path chemin(String nom) {
        Path chemin = dossier.resolve(nom).normalize();
        if (!dossier.equals(chemin.getParent())) {
            throw ApiException.introuvable("Fichier introuvable");
        }
        return chemin;
    }
}
