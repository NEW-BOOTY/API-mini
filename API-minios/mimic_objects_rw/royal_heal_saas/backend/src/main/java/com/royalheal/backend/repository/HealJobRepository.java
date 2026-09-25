package com.royalheal.backend.repository;
import com.royalheal.backend.model.HealJobEntity;
import org.springframework.data.jpa.repository.JpaRepository;
public interface HealJobRepository extends JpaRepository<HealJobEntity, String> {}
