package com.eventflow.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.LocalDate;
import java.time.LocalDateTime;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/** Metadonnees d'un rapport PDF genere ; le fichier est conserve sur disque. */
@Entity
@Table(name = "rapports")
@Getter
@Setter
@NoArgsConstructor
public class Rapport {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /** Simple identifiant (sans cle etrangere) : la suppression d'un evenement ne doit pas etre bloquee. */
    private Long evenementId;

    private String evenementTitre;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private TypeRapport type;

    @Column(nullable = false)
    private String nomFichier;

    /** Nom du fichier dans le dossier de stockage ; jamais expose par l'API. */
    @Column(nullable = false, unique = true, length = 80)
    private String cheminStockage;

    @ManyToOne(fetch = FetchType.EAGER, optional = false)
    @JoinColumn(name = "auteur_id", nullable = false)
    private Utilisateur auteur;

    @Column(nullable = false)
    private LocalDateTime dateGeneration = LocalDateTime.now();

    private LocalDate periodeDebut;

    private LocalDate periodeFin;
}
