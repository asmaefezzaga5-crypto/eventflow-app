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
import org.hibernate.annotations.OnDelete;
import org.hibernate.annotations.OnDeleteAction;

/** Evenement mis en favori par un utilisateur (BF-10). */
@Entity
@Table(name = "favoris",
        uniqueConstraints = @UniqueConstraint(columnNames = {"utilisateur_id", "evenement_id"}))
@Getter
@Setter
@NoArgsConstructor
public class Favori {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.EAGER, optional = false)
    @JoinColumn(name = "utilisateur_id", nullable = false)
    @OnDelete(action = OnDeleteAction.CASCADE)
    private Utilisateur utilisateur;

    // Si l'evenement est supprime, ses favoris disparaissent avec lui (cle etrangere en cascade).
    @ManyToOne(fetch = FetchType.EAGER, optional = false)
    @JoinColumn(name = "evenement_id", nullable = false)
    @OnDelete(action = OnDeleteAction.CASCADE)
    private Evenement evenement;

    @Column(nullable = false)
    private LocalDateTime dateAjout = LocalDateTime.now();
}
