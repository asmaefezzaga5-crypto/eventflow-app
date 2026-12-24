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
import java.time.LocalDateTime;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/** Un billet par place reservee, porteur d'un QR Code signe et utilisable une seule fois. */
@Entity
@Table(name = "billets")
@Getter
@Setter
@NoArgsConstructor
public class Billet {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.EAGER, optional = false)
    @JoinColumn(name = "reservation_id", nullable = false)
    private Reservation reservation;

    @Column(nullable = false, unique = true, length = 200)
    private String codeQR;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private StatutBillet statut = StatutBillet.VALIDE;

    @Column(nullable = false)
    private LocalDateTime dateEmission = LocalDateTime.now();

    private LocalDateTime dateValidation;

    /** Siege attribue pour un evenement a places numerotees (BF-13), sinon null. */
    @ManyToOne(fetch = FetchType.EAGER)
    @JoinColumn(name = "siege_id")
    private Siege siege;

    @ManyToOne(fetch = FetchType.EAGER)
    @JoinColumn(name = "valide_par_id")
    private Utilisateur validePar;
}
