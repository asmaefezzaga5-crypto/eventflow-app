package com.eventflow.repository;

import com.eventflow.domain.PlanSalle;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PlanSalleRepository extends JpaRepository<PlanSalle, Long> {

    Optional<PlanSalle> findByEvenementId(Long evenementId);
}
