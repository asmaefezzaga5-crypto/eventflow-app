package com.eventflow.service;

import com.eventflow.domain.Connexion;
import com.eventflow.domain.Evenement;
import com.eventflow.domain.Message;
import com.eventflow.domain.Reservation;
import com.eventflow.domain.Role;
import com.eventflow.domain.StatutConnexion;
import com.eventflow.domain.StatutEvenement;
import com.eventflow.domain.StatutReservation;
import com.eventflow.domain.StatutUtilisateur;
import com.eventflow.domain.TypeNotification;
import com.eventflow.domain.Utilisateur;
import com.eventflow.dto.EtatConnexion;
import com.eventflow.dto.ProfilPublic;
import com.eventflow.exception.ApiException;
import com.eventflow.repository.ConnexionRepository;
import com.eventflow.repository.EvenementRepository;
import com.eventflow.repository.MessageRepository;
import com.eventflow.repository.ReservationRepository;
import com.eventflow.repository.UtilisateurRepository;
import java.time.LocalDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Profils publics, participants, demandes de connexion et messagerie (BF-19 a BF-22). */
@Service
public class NetworkingService {

    static final int MESSAGE_MAX = 1000;

    private final UtilisateurRepository utilisateurs;
    private final ConnexionRepository connexions;
    private final MessageRepository messages;
    private final EvenementRepository evenements;
    private final ReservationRepository reservations;
    private final NotificationService notifications;

    public NetworkingService(UtilisateurRepository utilisateurs,
                             ConnexionRepository connexions,
                             MessageRepository messages,
                             EvenementRepository evenements,
                             ReservationRepository reservations,
                             NotificationService notifications) {
        this.utilisateurs = utilisateurs;
        this.connexions = connexions;
        this.messages = messages;
        this.evenements = evenements;
        this.reservations = reservations;
        this.notifications = notifications;
    }

    // ---------------------------------------------------------------- profils

    @Transactional(readOnly = true)
    public ProfilPublic profilPublic(Utilisateur moi, Long id) {
        return versProfil(moi, actif(id));
    }

    /** Participants confirmes d'un evenement, visibles par les participants, l'organisateur et l'administrateur. */
    @Transactional(readOnly = true)
    public List<ProfilPublic> participants(Utilisateur moi, Long evenementId) {
        Evenement e = evenements.findById(evenementId)
                .filter(ev -> ev.getStatut() == StatutEvenement.APPROUVE || ev.getStatut() == StatutEvenement.TERMINE)
                .orElseThrow(() -> ApiException.introuvable("Evenement introuvable"));

        List<Reservation> confirmees =
                reservations.findByEvenementAndStatutOrderByDateReservationAsc(e, StatutReservation.CONFIRMEE);

        boolean organisateur = e.getOrganisateur().getId().equals(moi.getId());
        boolean admin = moi.getRole() == Role.ADMINISTRATEUR;
        boolean participe = confirmees.stream().anyMatch(r -> r.getParticipant().getId().equals(moi.getId()));
        if (!organisateur && !admin && !participe) {
            throw ApiException.interdit("Reservez une place pour voir les autres participants");
        }

        Map<Long, Utilisateur> uniques = new LinkedHashMap<>();
        for (Reservation r : confirmees) {
            Utilisateur p = r.getParticipant();
            if (!p.getId().equals(moi.getId()) && p.getStatut() == StatutUtilisateur.ACTIF) {
                uniques.putIfAbsent(p.getId(), p);
            }
        }
        return uniques.values().stream().map(p -> versProfil(moi, p)).toList();
    }

    // ------------------------------------------------------------ connexions

    @Transactional
    public Connexion envoyerDemande(Utilisateur moi, Long destinataireId) {
        if (moi.getId().equals(destinataireId)) {
            throw ApiException.demandeInvalide("Vous ne pouvez pas vous connecter a vous-meme");
        }
        Utilisateur destinataire = actif(destinataireId);

        Optional<Connexion> existante = trouver(moi, destinataire);
        if (existante.isPresent()) {
            Connexion c = existante.get();
            switch (c.getStatut()) {
                case ACCEPTEE -> throw ApiException.demandeInvalide("Vous etes deja connectes");
                case EN_ATTENTE -> {
                    if (c.getDemandeur().getId().equals(moi.getId())) {
                        return c; // demande deja envoyee : sans effet
                    }
                    // L'autre personne avait deja fait la demande : on l'accepte.
                    c.setStatut(StatutConnexion.ACCEPTEE);
                    c.setDateReponse(LocalDateTime.now());
                    return connexions.save(c);
                }
                case REFUSEE -> {
                    c.setDemandeur(moi);
                    c.setDestinataire(destinataire);
                    c.setStatut(StatutConnexion.EN_ATTENTE);
                    c.setDateCreation(LocalDateTime.now());
                    c.setDateReponse(null);
                    return connexions.save(c);
                }
                default -> throw new IllegalStateException();
            }
        }

        Connexion c = new Connexion();
        c.setDemandeur(moi);
        c.setDestinataire(destinataire);
        return connexions.save(c);
    }

    @Transactional
    public Connexion repondre(Utilisateur moi, Long connexionId, boolean accepter) {
        Connexion c = connexions.findById(connexionId)
                .orElseThrow(() -> ApiException.introuvable("Demande introuvable"));
        if (!c.getDestinataire().getId().equals(moi.getId())) {
            throw ApiException.interdit("Cette demande ne vous est pas adressee");
        }
        if (c.getStatut() != StatutConnexion.EN_ATTENTE) {
            throw ApiException.demandeInvalide("Cette demande a deja recu une reponse");
        }
        c.setStatut(accepter ? StatutConnexion.ACCEPTEE : StatutConnexion.REFUSEE);
        c.setDateReponse(LocalDateTime.now());
        return connexions.save(c);
    }

    @Transactional(readOnly = true)
    public List<Connexion> mesConnexions(Utilisateur moi) {
        return connexions.acceptees(moi);
    }

    @Transactional(readOnly = true)
    public List<Connexion> demandesRecues(Utilisateur moi) {
        return connexions.findByDestinataireAndStatutOrderByDateCreationDesc(moi, StatutConnexion.EN_ATTENTE);
    }

    /** L'autre personne de la connexion, vue depuis {@code moi}. */
    public static Utilisateur autre(Connexion c, Utilisateur moi) {
        return c.getDemandeur().getId().equals(moi.getId()) ? c.getDestinataire() : c.getDemandeur();
    }

    @Transactional(readOnly = true)
    public ProfilPublic personne(Connexion c, Utilisateur moi) {
        return versProfil(moi, autre(c, moi));
    }

    // ------------------------------------------------------------- messagerie

    /** Historique de la conversation ; les messages recus sont marques comme lus. */
    @Transactional
    public List<Message> messages(Utilisateur moi, Long connexionId) {
        Connexion c = connexionAcceptee(moi, connexionId);
        messages.marquerLus(c, moi);
        return messages.findByConnexionOrderByDateEnvoiAscIdAsc(c);
    }

    @Transactional
    public Message envoyerMessage(Utilisateur moi, Long connexionId, String contenu) {
        String texte = contenu == null ? "" : contenu.trim();
        if (texte.isEmpty()) {
            throw ApiException.demandeInvalide("Le message est vide");
        }
        if (texte.length() > MESSAGE_MAX) {
            throw ApiException.demandeInvalide("Message trop long (" + MESSAGE_MAX + " caracteres maximum)");
        }
        Connexion c = connexionAcceptee(moi, connexionId);

        Message m = new Message();
        m.setConnexion(c);
        m.setExpediteur(moi);
        m.setContenu(texte);
        m = messages.save(m);

        String extrait = texte.length() > 80 ? texte.substring(0, 80) + "…" : texte;
        notifications.notifier(autre(c, moi), TypeNotification.NOUVEAU_MESSAGE,
                "Nouveau message", moi.getNom() + " : " + extrait);
        return m;
    }

    @Transactional(readOnly = true)
    public Message dernierMessage(Connexion c) {
        return messages.findFirstByConnexionOrderByDateEnvoiDescIdDesc(c).orElse(null);
    }

    @Transactional(readOnly = true)
    public int nbNonLus(Connexion c, Utilisateur moi) {
        return (int) messages.countByConnexionAndExpediteurNotAndLuFalse(c, moi);
    }

    // ----------------------------------------------------------------- prive

    private Connexion connexionAcceptee(Utilisateur moi, Long connexionId) {
        Connexion c = connexions.findById(connexionId)
                .orElseThrow(() -> ApiException.introuvable("Conversation introuvable"));
        boolean membre = c.getDemandeur().getId().equals(moi.getId())
                || c.getDestinataire().getId().equals(moi.getId());
        if (!membre) {
            throw ApiException.interdit("Cette conversation ne vous concerne pas");
        }
        if (c.getStatut() != StatutConnexion.ACCEPTEE) {
            throw ApiException.demandeInvalide("La connexion n'est pas acceptee");
        }
        return c;
    }

    private Utilisateur actif(Long id) {
        return utilisateurs.findById(id)
                .filter(u -> u.getStatut() == StatutUtilisateur.ACTIF)
                .orElseThrow(() -> ApiException.introuvable("Utilisateur introuvable"));
    }

    private Optional<Connexion> trouver(Utilisateur a, Utilisateur b) {
        return connexions.entre(a, b).stream().findFirst();
    }

    private ProfilPublic versProfil(Utilisateur moi, Utilisateur autre) {
        EtatConnexion etat = EtatConnexion.AUCUNE;
        Long connexionId = null;
        if (!moi.getId().equals(autre.getId())) {
            Optional<Connexion> c = trouver(moi, autre);
            if (c.isPresent()) {
                connexionId = c.get().getId();
                etat = switch (c.get().getStatut()) {
                    case ACCEPTEE -> EtatConnexion.CONNECTES;
                    case EN_ATTENTE -> c.get().getDemandeur().getId().equals(moi.getId())
                            ? EtatConnexion.DEMANDE_ENVOYEE
                            : EtatConnexion.DEMANDE_RECUE;
                    case REFUSEE -> EtatConnexion.AUCUNE;
                };
            }
        }
        return new ProfilPublic(autre.getId(), autre.getNom(), autre.getPhoto(), autre.getVille(), autre.getBio(),
                ProfilService.decouper(autre.getCentresInteretCsv()), etat, connexionId);
    }
}
