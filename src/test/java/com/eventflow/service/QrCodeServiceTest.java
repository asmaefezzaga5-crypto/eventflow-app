package com.eventflow.service;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.Test;

class QrCodeServiceTest {

    private static final String SECRET = "MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY=";
    private static final String AUTRE_SECRET = "YWJjZGVmZ2hpamtsbW5vcHFyc3R1dnd4eXowMTIzNDU=";

    private final QrCodeService service = new QrCodeService(SECRET);

    @Test
    void un_code_genere_est_authentique() {
        assertTrue(service.estAuthentique(service.generer()));
    }

    @Test
    void deux_codes_sont_toujours_differents() {
        assertNotEquals(service.generer(), service.generer());
    }

    @Test
    void un_code_modifie_est_refuse() {
        String code = service.generer();
        char dernier = code.charAt(code.length() - 1);
        String falsifie = code.substring(0, code.length() - 1) + (dernier == 'A' ? 'B' : 'A');
        assertFalse(service.estAuthentique(falsifie));
    }

    @Test
    void un_code_signe_avec_une_autre_cle_est_refuse() {
        String code = new QrCodeService(AUTRE_SECRET).generer();
        assertFalse(service.estAuthentique(code));
    }

    @Test
    void un_texte_quelconque_est_refuse() {
        assertFalse(service.estAuthentique(null));
        assertFalse(service.estAuthentique(""));
        assertFalse(service.estAuthentique("n'importe quoi"));
        assertFalse(service.estAuthentique("EF1.abc"));
    }
}
