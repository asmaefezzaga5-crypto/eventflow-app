package com.eventflow.controller;

import com.eventflow.domain.Notification;
import com.eventflow.security.CurrentUserService;
import com.eventflow.service.NotificationService;
import java.util.List;
import org.springframework.graphql.data.method.annotation.Argument;
import org.springframework.graphql.data.method.annotation.MutationMapping;
import org.springframework.graphql.data.method.annotation.QueryMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Controller;

@Controller
public class NotificationController {

    private final NotificationService notificationService;
    private final CurrentUserService currentUser;

    public NotificationController(NotificationService notificationService, CurrentUserService currentUser) {
        this.notificationService = notificationService;
        this.currentUser = currentUser;
    }

    @QueryMapping
    @PreAuthorize("isAuthenticated()")
    public List<Notification> mesNotifications(@Argument boolean nonLuesSeulement) {
        return notificationService.mesNotifications(currentUser.utilisateurRequis(), nonLuesSeulement);
    }

    @QueryMapping
    @PreAuthorize("isAuthenticated()")
    public int nbNotificationsNonLues() {
        return notificationService.nombreNonLues(currentUser.utilisateurRequis());
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public Notification marquerNotificationLue(@Argument Long id) {
        return notificationService.marquerLue(id, currentUser.utilisateurRequis());
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public int marquerToutesNotificationsLues() {
        return notificationService.marquerToutesLues(currentUser.utilisateurRequis());
    }

    @MutationMapping
    @PreAuthorize("isAuthenticated()")
    public boolean enregistrerJetonFcm(@Argument String jeton) {
        return notificationService.enregistrerJeton(currentUser.utilisateurRequis(), jeton);
    }
}
