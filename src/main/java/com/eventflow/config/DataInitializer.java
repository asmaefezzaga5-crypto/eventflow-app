package com.eventflow.config;

import com.eventflow.domain.Categorie;
import com.eventflow.domain.Role;
import com.eventflow.domain.Utilisateur;
import com.eventflow.repository.CategorieRepository;
import com.eventflow.repository.UtilisateurRepository;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

/** Donnees de depart : categories d'evenements et compte administrateur (attribue par le systeme, BF-01). */
@Component
public class DataInitializer implements ApplicationRunner {

    private final CategorieRepository categories;
    private final UtilisateurRepository utilisateurs;
    private final PasswordEncoder encodeur;
    private final String adminNom;
    private final String adminEmail;
    private final String adminMotDePasse;

    public DataInitializer(CategorieRepository categories, UtilisateurRepository utilisateurs,
                           PasswordEncoder encodeur,
                           @Value("${eventflow.admin.nom}") String adminNom,
                           @Value("${eventflow.admin.email}") String adminEmail,
                           @Value("${eventflow.admin.mot-de-passe}") String adminMotDePasse) {
        this.categories = categories;
        this.utilisateurs = utilisateurs;
        this.encodeur = encodeur;
        this.adminNom = adminNom;
        this.adminEmail = adminEmail;
        this.adminMotDePasse = adminMotDePasse;
    }

    @Override
    public void run(ApplicationArguments args) {
        if (categories.count() == 0) {
            categories.saveAll(List.of(
                    new Categorie("Universitaire", "Conferences, ateliers et vie etudiante"),
                    new Categorie("Culturel", "Concerts, expositions, festivals"),
                    new Categorie("Sportif", "Tournois, courses, seances collectives"),
                    new Categorie("Professionnel", "Salons, rencontres et formations")));
        }
        String email = adminEmail.toLowerCase();
        if (!utilisateurs.existsByEmail(email)) {
            Utilisateur admin = new Utilisateur();
            admin.setNom(adminNom);
            admin.setEmail(email);
            admin.setMotDePasseHash(encodeur.encode(adminMotDePasse));
            admin.setRole(Role.ADMINISTRATEUR);
            utilisateurs.save(admin);
        }
    }
}
