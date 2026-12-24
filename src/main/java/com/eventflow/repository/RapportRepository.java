package com.eventflow.repository;

import com.eventflow.domain.Rapport;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

public interface RapportRepository extends JpaRepository<Rapport, Long> {

    List<Rapport> findAllByOrderByDateGenerationDesc();
}
