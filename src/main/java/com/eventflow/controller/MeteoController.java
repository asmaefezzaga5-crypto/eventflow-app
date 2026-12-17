package com.eventflow.controller;

import com.eventflow.domain.Evenement;
import com.eventflow.dto.Meteo;
import com.eventflow.service.MeteoService;
import org.springframework.graphql.data.method.annotation.SchemaMapping;
import org.springframework.stereotype.Controller;

@Controller
public class MeteoController {

    private final MeteoService meteoService;

    public MeteoController(MeteoService meteoService) {
        this.meteoService = meteoService;
    }

    /** Champ Evenement.meteo : calcule seulement si le client le demande. */
    @SchemaMapping(typeName = "Evenement", field = "meteo")
    public Meteo meteo(Evenement evenement) {
        return meteoService.prevision(evenement).orElse(null);
    }
}
