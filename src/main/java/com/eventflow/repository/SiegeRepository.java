package com.eventflow.repository;

import com.eventflow.domain.PlanSalle;
import com.eventflow.domain.Siege;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

public interface SiegeRepository extends JpaRepository<Siege, Long> {

    List<Siege> findByPlanOrderByRangeeAscNumeroAsc(PlanSalle plan);

    List<Siege> findByPlanAndOccupeFalseOrderByRangeeAscNumeroAsc(PlanSalle plan);
}
