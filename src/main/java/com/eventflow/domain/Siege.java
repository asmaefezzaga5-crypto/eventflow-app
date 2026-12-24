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
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

@Entity
@Table(name = "sieges",
        uniqueConstraints = @UniqueConstraint(columnNames = {"plan_id", "rangee", "numero"}))
@Getter
@Setter
@NoArgsConstructor
public class Siege {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.EAGER, optional = false)
    @JoinColumn(name = "plan_id", nullable = false)
    private PlanSalle plan;

    @Column(nullable = false, length = 3)
    private String rangee;

    @Column(nullable = false)
    private int numero;

    @Column(nullable = false)
    private boolean occupe;

    /** Libelle affiche a l'ecran, par exemple A12. */
    public String libelle() {
        return rangee + numero;
    }
}
