package com.royalheal.backend.repository;
import com.royalheal.backend.model.UsageEventEntity;
import org.springframework.data.jpa.repository.JpaRepository;
public interface UsageEventRepository extends JpaRepository<UsageEventEntity, String> {}
