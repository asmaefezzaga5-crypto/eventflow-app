package com.eventflow.service;

import com.eventflow.domain.Evenement;
import com.eventflow.dto.Meteo;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;

/**
 * Meteo prevue au lieu et a la date d'un evenement (BF-09), via l'API REST Open-Meteo
 * (gratuite, sans cle). Les previsions couvrent 16 jours : au-dela, aucune meteo n'est renvoyee.
 * Une panne de l'API ne fait jamais echouer la requete GraphQL : le champ vaut simplement null.
 */
@Service
public class MeteoService {

    private static final Logger LOG = LoggerFactory.getLogger(MeteoService.class);
    static final int FENETRE_JOURS = 15;
    private static final Duration DUREE_CACHE = Duration.ofHours(1);
    private static final String DONNEES_JOURNALIERES =
            "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,wind_speed_10m_max";

    private record Entree(Meteo meteo, Instant expire) {
    }

    private final RestClient http;
    private final ObjectMapper mapper;
    private final String url;
    private final Map<String, Entree> cache = new ConcurrentHashMap<>();

    public MeteoService(RestClient.Builder builder, ObjectMapper mapper,
                        @Value("${eventflow.meteo.url:https://api.open-meteo.com/v1/forecast}") String url) {
        this.http = builder.requestFactory(new org.springframework.http.client.SimpleClientHttpRequestFactory() {{ setConnectTimeout(2000); setReadTimeout(2000); }}).build();
        this.mapper = mapper;
        this.url = url;
    }

    public Optional<Meteo> prevision(Evenement e) {
        if (e.getLatitude() == null || e.getLongitude() == null || e.getDateDebut() == null) {
            return Optional.empty();
        }
        LocalDate jour = e.getDateDebut().toLocalDate();
        if (!dansFenetre(jour, LocalDate.now())) {
            return Optional.empty();
        }
        String cle = String.format("%.2f|%.2f|%s", e.getLatitude(), e.getLongitude(), jour);
        Entree enCache = cache.get(cle);
        if (enCache != null && enCache.expire().isAfter(Instant.now())) {
            return Optional.of(enCache.meteo());
        }
        try {
            String corps = http.get()
                    .uri(url + "?latitude={lat}&longitude={lon}&daily={daily}&timezone=auto"
                            + "&start_date={jour}&end_date={jour}",
                            Map.of("lat", e.getLatitude(), "lon", e.getLongitude(),
                                    "daily", DONNEES_JOURNALIERES, "jour", jour.toString()))
                    .retrieve()
                    .body(String.class);
            Meteo meteo = lire(mapper.readTree(corps));
            cache.put(cle, new Entree(meteo, Instant.now().plus(DUREE_CACHE)));
            return Optional.of(meteo);
        } catch (Exception ex) {
            LOG.warn("Meteo indisponible pour l'evenement {} : {}", e.getId(), ex.getMessage());
            return Optional.empty();
        }
    }

    /** Vrai si la date est entre aujourd'hui et aujourd'hui + 15 jours (fenetre de prevision). */
    static boolean dansFenetre(LocalDate jour, LocalDate aujourdhui) {
        long ecart = ChronoUnit.DAYS.between(aujourdhui, jour);
        return ecart >= 0 && ecart <= FENETRE_JOURS;
    }

    /** Extrait la meteo de la premiere journee de la reponse Open-Meteo. */
    static Meteo lire(JsonNode racine) {
        JsonNode daily = racine.path("daily");
        if (daily.isMissingNode() || daily.path("weather_code").isEmpty()) {
            throw new IllegalArgumentException("Reponse Open-Meteo inattendue");
        }
        int code = daily.path("weather_code").path(0).asInt();
        double tMin = daily.path("temperature_2m_min").path(0).asDouble();
        double tMax = daily.path("temperature_2m_max").path(0).asDouble();
        int pluie = (int) Math.round(daily.path("precipitation_probability_max").path(0).asDouble());
        double vent = daily.path("wind_speed_10m_max").path(0).asDouble();
        return new Meteo(code, libelle(code), tMin, tMax, pluie, vent, alerte(code, pluie, vent, tMax));
    }

    static String libelle(int code) {
        if (code == 0) {
            return "Ciel degage";
        }
        if (code <= 3) {
            return "Partiellement nuageux";
        }
        if (code == 45 || code == 48) {
            return "Brouillard";
        }
        return libellePrecipitations(code);
    }

    private static String libellePrecipitations(int code) {
        if (code >= 51 && code <= 67) {
            return "Pluie";
        }
        if (code >= 71 && code <= 77) {
            return "Neige";
        }
        if (code >= 80 && code <= 82) {
            return "Averses";
        }
        if (code >= 95) {
            return "Orage";
        }
        return "Variable";
    }

    /** Alerte BF-37 : orage, pluie probable, vent fort ou chaleur extreme ; null sinon. */
    static String alerte(int code, int probabilitePluie, double ventKmh, double temperatureMax) {
        if (code >= 95) {
            return "Orage prevu";
        }
        if (probabilitePluie >= 60) {
            return "Forte probabilite de pluie (" + probabilitePluie + " %)";
        }
        if (ventKmh >= 40) {
            return "Vent fort prevu (" + Math.round(ventKmh) + " km/h)";
        }
        if (temperatureMax >= 38) {
            return "Chaleur extreme prevue (" + Math.round(temperatureMax) + " C)";
        }
        return null;
    }
}
