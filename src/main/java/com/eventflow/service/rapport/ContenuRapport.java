package com.eventflow.service.rapport;

import java.time.LocalDateTime;
import java.util.List;

/** Description d'un rapport, independante de la base et de la mise en page. */
public record ContenuRapport(String titre, String sujet, String organisateur, LocalDateTime genereLe,
                             List<Bloc> blocs, List<String> synthese) {

    public sealed interface Bloc permits Section, Texte, Fiche, Tableau, Graphique {
    }

    public record Section(String titre) implements Bloc {
    }

    public record Texte(String texte) implements Bloc {
    }

    public record Fiche(List<Ligne> lignes) implements Bloc {
    }

    public record Ligne(String libelle, String valeur) {
    }

    public record Tableau(List<String> entetes, float[] largeurs, List<List<String>> lignes) implements Bloc {
    }

    /** Courbe si {@code courbe} est vrai, histogramme sinon. */
    public record Graphique(String titre, boolean courbe, List<String> etiquettes, List<Integer> valeurs)
            implements Bloc {
    }
}
