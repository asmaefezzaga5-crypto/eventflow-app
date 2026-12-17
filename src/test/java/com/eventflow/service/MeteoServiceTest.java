package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.eventflow.dto.Meteo;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.LocalDate;
import org.junit.jupiter.api.Test;

class MeteoServiceTest {

    private static final ObjectMapper MAPPER = new ObjectMapper();

    private static String reponse(int code, double tMax, double tMin, int pluie, double vent) {
        return "{\"daily\":{\"weather_code\":[" + code + "],\"temperature_2m_max\":[" + tMax
                + "],\"temperature_2m_min\":[" + tMin + "],\"precipitation_probability_max\":[" + pluie
                + "],\"wind_speed_10m_max\":[" + vent + "]}}";
    }

    @Test
    void la_fenetre_de_prevision_va_de_aujourd_hui_a_quinze_jours() {
        LocalDate aujourdhui = LocalDate.of(2026, 12, 17);

        assertTrue(MeteoService.dansFenetre(aujourdhui, aujourdhui));
        assertTrue(MeteoService.dansFenetre(aujourdhui.plusDays(15), aujourdhui));
        assertFalse(MeteoService.dansFenetre(aujourdhui.plusDays(16), aujourdhui));
        assertFalse(MeteoService.dansFenetre(aujourdhui.minusDays(1), aujourdhui));
    }

    @Test
    void une_journee_ensoleillee_n_a_pas_d_alerte() throws Exception {
        Meteo m = MeteoService.lire(MAPPER.readTree(reponse(0, 22.4, 12.1, 5, 15)));

        assertEquals("Ciel degage", m.libelle());
        assertEquals(22.4, m.temperatureMax());
        assertEquals(12.1, m.temperatureMin());
        assertEquals(5, m.probabilitePluie());
        assertNull(m.alerte());
    }

    @Test
    void une_forte_probabilite_de_pluie_declenche_une_alerte() throws Exception {
        Meteo m = MeteoService.lire(MAPPER.readTree(reponse(61, 15, 9, 80, 10)));

        assertEquals("Pluie", m.libelle());
        assertTrue(m.alerte().contains("pluie"));
    }

    @Test
    void le_vent_fort_la_chaleur_et_l_orage_declenchent_une_alerte() {
        assertTrue(MeteoService.alerte(1, 0, 55, 20).contains("Vent"));
        assertTrue(MeteoService.alerte(0, 0, 10, 41).contains("Chaleur"));
        assertTrue(MeteoService.alerte(95, 0, 10, 20).contains("Orage"));
        assertNull(MeteoService.alerte(0, 59, 39, 37));
    }

    @Test
    void les_codes_meteo_ont_un_libelle() {
        assertEquals("Partiellement nuageux", MeteoService.libelle(2));
        assertEquals("Brouillard", MeteoService.libelle(45));
        assertEquals("Neige", MeteoService.libelle(73));
        assertEquals("Averses", MeteoService.libelle(81));
        assertEquals("Orage", MeteoService.libelle(99));
    }

    @Test
    void une_reponse_inattendue_est_refusee() throws Exception {
        assertThrows(IllegalArgumentException.class,
                () -> MeteoService.lire(MAPPER.readTree("{\"error\":true}")));
    }
}
