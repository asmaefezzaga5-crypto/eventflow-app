package com.eventflow.controller;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import com.eventflow.domain.Evenement;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.repository.CategorieRepository;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.EvenementService;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.authentication.AuthenticationCredentialsNotFoundException;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.junit.jupiter.SpringExtension;

@ExtendWith(SpringExtension.class)
@ContextConfiguration(classes = EvenementControllerSecurityTest.Config.class)
class EvenementControllerSecurityTest {

    @Configuration
    @EnableMethodSecurity
    static class Config {
        @Bean
        EvenementService evenementService() {
            return mock(EvenementService.class);
        }

        @Bean
        CategorieRepository categorieRepository() {
            return mock(CategorieRepository.class);
        }

        @Bean
        CurrentUserService currentUserService() {
            return mock(CurrentUserService.class);
        }

        @Bean
        EvenementController evenementController(
                EvenementService evenementService,
                CategorieRepository categorieRepository,
                CurrentUserService currentUserService) {
            return new EvenementController(evenementService, categorieRepository, currentUserService);
        }
    }

    @Autowired
    private EvenementController controller;

    @Autowired
    private EvenementService evenementService;

    @BeforeEach
    void resetMocks() {
        Mockito.reset(evenementService);
    }

    @Test
    void anonyme_ne_peut_pas_appeler_evenementsAModerer() {
        assertThrows(AuthenticationCredentialsNotFoundException.class, () -> controller.evenementsAModerer());
        verifyNoInteractions(evenementService);
    }

    @Test
    @WithMockUser(roles = "PARTICIPANT")
    void participant_ne_peut_pas_appeler_evenementsAModerer() {
        assertThrows(AccessDeniedException.class, () -> controller.evenementsAModerer());
        verifyNoInteractions(evenementService);
    }

    @Test
    @WithMockUser(roles = "ORGANISATEUR")
    void organisateur_ne_peut_pas_appeler_evenementsAModerer() {
        assertThrows(AccessDeniedException.class, () -> controller.evenementsAModerer());
        verifyNoInteractions(evenementService);
    }

    @Test
    @WithMockUser(roles = "ADMINISTRATEUR")
    void administrateur_peut_appeler_evenementsAModerer() {
        Evenement e = new Evenement();
        e.setId(10L);
        e.setTitre("Conférence IA");
        e.setStatut(StatutEvenement.EN_ATTENTE);
        when(evenementService.aModerer()).thenReturn(List.of(e));

        List<Evenement> resultat = controller.evenementsAModerer();
        assertEquals(1, resultat.size());
        assertEquals(StatutEvenement.EN_ATTENTE, resultat.get(0).getStatut());
    }

    @Test
    @WithMockUser(roles = "ORGANISATEUR")
    void organisateur_ne_peut_pas_appeler_modererEvenement() {
        assertThrows(AccessDeniedException.class, () -> controller.modererEvenement(1L, StatutEvenement.APPROUVE));
        verifyNoInteractions(evenementService);
    }

    @Test
    @WithMockUser(roles = "PARTICIPANT")
    void participant_ne_peut_pas_appeler_mesEvenements() {
        assertThrows(AccessDeniedException.class, () -> controller.mesEvenements());
        verifyNoInteractions(evenementService);
    }
}
