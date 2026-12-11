package com.eventflow.dto;

import com.eventflow.domain.Utilisateur;

public record AuthPayload(String token, Utilisateur utilisateur) {
}
