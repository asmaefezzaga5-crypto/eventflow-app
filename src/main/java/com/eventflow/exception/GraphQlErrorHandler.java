package com.eventflow.exception;

import graphql.GraphQLError;
import graphql.GraphqlErrorBuilder;
import graphql.schema.DataFetchingEnvironment;
import org.springframework.graphql.data.method.annotation.GraphQlExceptionHandler;
import org.springframework.graphql.execution.ErrorType;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.authentication.DisabledException;
import org.springframework.web.bind.annotation.ControllerAdvice;

@ControllerAdvice
public class GraphQlErrorHandler {

    @GraphQlExceptionHandler
    public GraphQLError handleApi(ApiException ex, DataFetchingEnvironment env) {
        return build(ex.getType(), ex.getMessage(), env);
    }

    @GraphQlExceptionHandler
    public GraphQLError handleBadCredentials(BadCredentialsException ex, DataFetchingEnvironment env) {
        return build(ErrorType.UNAUTHORIZED, "Email ou mot de passe incorrect", env);
    }

    @GraphQlExceptionHandler
    public GraphQLError handleDisabled(DisabledException ex, DataFetchingEnvironment env) {
        return build(ErrorType.FORBIDDEN, "Compte suspendu", env);
    }

    private GraphQLError build(ErrorType type, String message, DataFetchingEnvironment env) {
        return GraphqlErrorBuilder.newError(env).errorType(type).message(message).build();
    }
}
