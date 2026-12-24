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
import jakarta.persistence.Index;
import java.time.LocalDateTime;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Demande d'un participant sur la liste d'attente d'un evenement complet (le rang suit l'ordre des identifiants).
 * Les demandes sont conservees apres confirmation, expiration ou annulation : seule une demande ouverte
 * (EN_ATTENTE ou PROPOSEE) est autorisee par participant et par evenement, ce que le service garantit
 * sous le verrou de l'evenement.
 */
@Entity
@Table(name = "liste_attente", indexes = {
        @Index(name = "idx_attente_evenement_statut", columnList = "evenement_id, statut"),
        @Index(name = "idx_attente_participant", columnList = "participant_id")
})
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

    /** Les lignes existantes avant l'historique prennent EN_ATTENTE grace a la valeur par defaut de la colonne. */
    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20, columnDefinition = "varchar(20) not null default 'EN_ATTENTE'")
    private StatutAttente statut = StatutAttente.EN_ATTENTE;

    /** Moment ou une place a ete proposee (et retenue). */
    private LocalDateTime dateProposition;

    /** Echeance de confirmation de la proposition. */
    private LocalDateTime dateLimiteConfirmation;

    /** Moment ou la demande s'est terminee (confirmee, expiree ou annulee). */
    private LocalDateTime dateCloture;

    /** Reservation creee lorsque la proposition est confirmee. */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "reservation_id")
    private Reservation reservation;
}
