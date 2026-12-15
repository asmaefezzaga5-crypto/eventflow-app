package com.eventflow.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.LocalDateTime;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/** Inscription d'un participant sur la liste d'attente d'un evenement complet (le rang suit l'ordre des identifiants). */
@Entity
@Table(name = "liste_attente",
        uniqueConstraints = @UniqueConstraint(columnNames = {"participant_id", "evenement_id"}))
@Getter
@Setter
@NoArgsConstructor
public class EntreeListeAttente {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.EAGER, optional = false)
    @JoinColumn(name = "participant_id", nullable = false)
    private Utilisateur participant;

    @ManyToOne(fetch = FetchType.EAGER, optional = false)
    @JoinColumn(name = "evenement_id", nullable = false)
    private Evenement evenement;

    @Column(nullable = false)
    private int nombrePlaces;

    @Column(nullable = false)
    private LocalDateTime dateInscription = LocalDateTime.now();
}
