package com.eventflow.domain;

import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.OneToOne;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/** Plan de salle d'un evenement a places numerotees : nbRangees x nbColonnes sieges. */
@Entity
@Table(name = "plans_salle")
@Getter
@Setter
@NoArgsConstructor
public class PlanSalle {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @OneToOne(fetch = FetchType.EAGER, optional = false)
    @JoinColumn(name = "evenement_id", nullable = false, unique = true)
    private Evenement evenement;

    private int nbRangees;

    private int nbColonnes;
}
