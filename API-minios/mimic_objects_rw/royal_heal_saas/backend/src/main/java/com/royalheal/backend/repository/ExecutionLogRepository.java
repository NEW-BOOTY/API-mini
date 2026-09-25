package com.royalheal.backend.repository;
import com.royalheal.backend.model.ExecutionLogEntity;
import org.springframework.data.jpa.repository.JpaRepository;
public interface ExecutionLogRepository extends JpaRepository<ExecutionLogEntity, String> {}
