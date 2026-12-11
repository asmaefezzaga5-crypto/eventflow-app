package com.eventflow.exception;

import org.springframework.graphql.execution.ErrorType;

/** Erreur metier convertie en erreur GraphQL (classification = ErrorType). */
public class ApiException extends RuntimeException {

    private final ErrorType type;

    public ApiException(ErrorType type, String message) {
        super(message);
        this.type = type;
    }

    public ErrorType getType() {
        return type;
    }

    public static ApiException demandeInvalide(String message) {
        return new ApiException(ErrorType.BAD_REQUEST, message);
    }

    public static ApiException introuvable(String message) {
        return new ApiException(ErrorType.NOT_FOUND, message);
    }

    public static ApiException interdit(String message) {
        return new ApiException(ErrorType.FORBIDDEN, message);
    }
}
