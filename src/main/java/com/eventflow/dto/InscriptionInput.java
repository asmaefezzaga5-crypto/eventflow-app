package com.eventflow.dto;

import com.eventflow.domain.Role;

public record InscriptionInput(String nom, String email, String motDePasse, Role role, String ville) {
}
